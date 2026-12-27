#!/bin/bash
# test-check-commit-features-relevance.sh — workflow/git-hooks + quality/doc-freshness.
#
# Un commit feat: ne doit pas passer seulement parce qu'une fiche quelconque est
# staged. La fiche/worklog staged doit couvrir au moins un fichier non-doc du
# commit via touches:.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-commit-relevance.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/back" "$tmp/src"
for s in check-commit-features.sh check-feature-freshness.sh build-feature-index.sh _lib.sh; do
  cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "commit-relevance-test"\n' > "$tmp/.ai/config.yml"

cat > "$tmp/.docs/features/back/real.md" <<'MD'
---
id: real
scope: back
title: Real
status: active
type: feature
depends_on: []
touches:
  - src/app.ts
---
# Real
MD

cat > "$tmp/.docs/features/back/unrelated.md" <<'MD'
---
id: unrelated
scope: back
title: Unrelated
status: active
type: feature
depends_on: []
touches:
  - src/other.ts
---
# Unrelated
MD

printf '# Real worklog\n' > "$tmp/.docs/features/back/real.worklog.md"

(
  cd "$tmp"
  git init -q
  git config user.email "test@example.com"
  git config user.name "test"
  git config core.hooksPath /dev/null
  printf 'seed\n' > src/app.ts
  printf 'seed\n' > src/other.ts
  git add -A >/dev/null
  git commit -qm "chore: seed"

  printf 'changed\n' > src/app.ts
  printf '\n- unrelated doc\n' >> .docs/features/back/unrelated.md
  git add src/app.ts .docs/features/back/unrelated.md >/dev/null
  set +e
  out="$(CLAUDE_COMMIT_MSG="feat: wrong feature doc" bash .ai/scripts/check-commit-features.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || fail "feat: avec fiche sans rapport aurait dû être refusé"
  grep -q "aucune ne couvre" <<<"$out" \
    || fail "message attendu absent pour fiche sans rapport"

  git reset -q
  git checkout -q -- src/app.ts .docs/features/back/unrelated.md

  printf 'changed\n' > src/app.ts
  printf '\n- real doc\n' >> .docs/features/back/real.md
  git add src/app.ts .docs/features/back/real.md >/dev/null
  CLAUDE_COMMIT_MSG="feat: real feature doc" bash .ai/scripts/check-commit-features.sh >/dev/null

  git reset -q
  git checkout -q -- src/app.ts .docs/features/back/real.md

  printf 'changed via worklog\n' > src/app.ts
  printf '\n- real worklog\n' >> .docs/features/back/real.worklog.md
  git add src/app.ts .docs/features/back/real.worklog.md >/dev/null
  CLAUDE_COMMIT_MSG="feat: real feature worklog" bash .ai/scripts/check-commit-features.sh >/dev/null

  printf 'message invalide via fichier\n' > msg.txt
  payload='{"tool_name":"Bash","tool_input":{"command":"git commit -F msg.txt"}}'
  set +e
  out="$(printf '%s\n' "$payload" | bash .ai/scripts/check-commit-features.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || fail "PreToolUse git commit -F aurait dû extraire et refuser le message invalide"

  payload='{"tool_name":"Bash","tool_input":{"command":"git commit --message=\"message invalide via option\""}}'
  set +e
  out="$(printf '%s\n' "$payload" | bash .ai/scripts/check-commit-features.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || fail "PreToolUse git commit --message= aurait dû extraire et refuser le message invalide"

  # AGT-7 : couverture élargie des formes non exercées ci-dessus, + régression
  # P1 (ordre des elif -m avant --message=). Index propre pour ne pas dépendre
  # du staging laissé par les blocs précédents.
  git reset -q
  run_check() {
    jq -nc --arg cmd "$1" '{tool_name: "Bash", tool_input: {command: $cmd}}' \
      | bash .ai/scripts/check-commit-features.sh >/dev/null 2>&1
  }

  set +e; run_check 'git commit -F "msg.txt"'; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "-F \"msg.txt\" (quoté double) aurait dû être extrait et refusé"

  set +e; run_check "git commit -F 'msg.txt'"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "-F 'msg.txt' (quoté simple) aurait dû être extrait et refusé"

  set +e; run_check "git commit -F $tmp/msg.txt"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "-F <chemin absolu> aurait dû être extrait et refusé"

  printf 'fix: valide via -F collé\n' > glued.txt
  set +e; run_check "git commit -Fglued.txt"; rc=$?; set -e
  [[ "$rc" -eq 0 ]] || fail "-Fglued.txt (forme collée sans espace) aurait dû être extrait et accepté"

  set +e; run_check "git commit --file=msg.txt"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--file=msg.txt aurait dû être extrait et refusé"

  set +e; run_check "git commit --file='msg.txt'"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--file='msg.txt' aurait dû être extrait et refusé"

  set +e; run_check 'git commit --file="msg.txt"'; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--file=\"msg.txt\" aurait dû être extrait et refusé"

  set +e; run_check "git commit --file msg.txt"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--file msg.txt (espace) aurait dû être extrait et refusé"

  set +e; run_check "git commit --message='message invalide via option simple'"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--message='...' (quoté simple) aurait dû être extrait et refusé"

  set +e; run_check "git commit --message=invalidemessage"; rc=$?; set -e
  [[ "$rc" -ne 0 ]] || fail "--message=... (bare, sans espace) aurait dû être extrait et refusé"

  # Hook Claude : seul le code 2 bloque la commande (le code 1 la laisse passer).
  set +e; run_check 'git commit -m "sans type"'; rc=$?; set -e
  [[ "$rc" -eq 2 ]] || fail "hook Claude : message invalide, code 2 attendu (reçu $rc)"
  printf 'autre\n' > src/app.ts; git add src/app.ts
  set +e; run_check 'npm test && git commit -m "feat: sans fiche"'; rc=$?; set -e
  [[ "$rc" -eq 2 ]] || fail "hook Claude : feat sans fiche, code 2 attendu (reçu $rc)"
  set +e; CLAUDE_COMMIT_MSG="sans type" bash .ai/scripts/check-commit-features.sh >/dev/null 2>&1; rc=$?; set -e
  [[ "$rc" -eq 1 ]] || fail "appel explicite : code 1 attendu (reçu $rc)"
  printf 'sans type\n' > bad.txt
  set +e; bash .ai/scripts/check-commit-features.sh bad.txt >/dev/null 2>&1; rc=$?; set -e
  [[ "$rc" -eq 1 ]] || fail "hook Git : code 1 attendu (reçu $rc)"
  # Ce qui n'est pas lisible sans ambiguïté avant l'exécution reste au hook Git.
  for ok in 'git add -A && git commit -m "feat: fiche ajoutée juste avant"' \
            'git commit --amend -m "feat: reprise"' \
            'git commit -a -m "feat: tout"' \
            'git commit -m "$msg"' \
            'cd /tmp/autre && git commit -m "init"' \
            'git -C /tmp/autre commit -m "init"' \
            'echo "git commit" ; grep -m "1" x' \
            $'cat > n.md <<\'EOF\'\ngit commit -m "exemple"\nEOF' \
            $'rg \'git add|git commit -m "wip"\' docs' \
            $'gh issue create --body "exemple :\ngit commit -m \'wip\'\nfin"' \
            'printf "fix: nouveau\n" > msg.txt && git commit -F msg.txt' \
            'git commit -m "feat: x" .docs/features/back/real.md src/app.ts' \
            'git -c core.autocrlf=false add .docs && git commit -m "feat: x"' ; do
    set +e; run_check "$ok"; rc=$?; set -e
    [[ "$rc" -eq 0 ]] || fail "hook Claude : refus à tort (code $rc) : $ok"
  done
  set +e; run_check 'git add -A && git commit -m "sans type"'; rc=$?; set -e
  [[ "$rc" -eq 2 ]] || fail "hook Claude : le format reste jugé après git add (reçu $rc)"
  # Formes collées, groupées ou par heredoc : lues comme les autres.
  for bad in 'git commit -m"wip"' "git commit -am 'wip'" 'git commit -qm "wip"' \
             $'git commit -m "$(cat <<\'EOF\'\nwip\n\nfix: plus bas\nEOF\n)"' \
             $'git commit -F - <<\'EOF\'\nwip\nEOF' \
             $'git commit -q \\\n  -m "wip"' ; do
    set +e; run_check "$bad"; rc=$?; set -e
    [[ "$rc" -eq 2 ]] || fail "hook Claude : code 2 attendu (reçu $rc) : $bad"
  done
  git reset -q; git checkout -q -- src/app.ts

  # Le message lu est celui du commit, pas un texte de la commande suivante.
  for ok in $'git commit -m "fix: ok" && cat > n.txt <<\'EOF\'\nbonjour\nEOF' \
            $'git commit -m "fix: ok" && gh pr create --body "$(cat <<\'EOF\'\nbonjour\nEOF\n)"' \
            'git commit --no-edit && docker run -m "512m" image' \
            'git commit --author "A B <a@b.c>" -m "fix: auteur; et suite" 2>&1 | tail -1' ; do
    set +e; run_check "$ok"; rc=$?; set -e
    [[ "$rc" -eq 0 ]] || fail "hook Claude : texte voisin pris pour le message (code $rc) : $ok"
  done

  # Un texte cité, un commentaire ou un séparateur échappé n'est pas une commande.
  for ok in 'rg -n "x\"y; git commit -m wip" .' \
            $'rg $\'x\\\'y; git commit -m wip\' .' \
            'rg "l'"'"'idée; git commit -m wip" .' \
            'ls # voir ; git commit -m wip' \
            'echo fin \; git commit -m wip' \
            $'echo voir \\\n  git commit -m wip' \
            $'echo a\\;\\\ngit commit -m wip' \
            'echo "$(rg "a; git commit -m wip" .)"' ; do
    set +e; run_check "$ok"; rc=$?; set -e
    [[ "$rc" -eq 0 ]] || fail "hook Claude : texte pris pour un commit (code $rc) : $ok"
  done
  # Une vraie commande après un guillemet échappé, une apostrophe citée ou un commentaire reste jugée.
  for bad in 'echo "x\"y"; git commit -m wip' \
             'echo "l'"'"'idée" && git commit -m wip' \
             'echo \" ; git commit -m wip' \
             $'# l\'étape ; "suite\ngit commit -m wip' \
             $'npm test && \\\ngit commit -m wip' \
             'echo a#b ; git commit -m wip' \
             $'find . -exec ls {} \\;\ngit commit -m wip' \
             $'# étape 1 ;\ngit commit -m wip' \
             $'npm test # lent &\ngit commit -m wip' \
             $'if true; then \\\ngit commit -m wip; fi' \
             $'{ \\\ngit commit -m wip; }' \
             $'npm t; \\\n\\\ngit commit -m wip' \
             'echo "$(date; echo "a b")" ; git commit -m wip' \
             '( npm test ) && git commit -m wip' \
             $'GIT_AUTHOR_NAME=x \\\ngit commit -m wip' \
             $'A="x y" B=$(date) \\\ngit commit -m wip' \
             $'>log 2>&1 \\\ngit commit -m wip' \
             $'env A=b \\\ngit commit -m wip' \
             $'if a; then b; elif \\\ngit commit -m wip; then c; else d; fi' \
             $'if a; then b; else \\\ngit commit -m wip; fi' \
             $'if \\\ngit commit -m wip; then c; fi' \
             $'while \\\ngit commit -m wip; do c; done' \
             $'until \\\ngit commit -m wip; do c; done' \
             $'for a in b; do \\\ngit commit -m wip; done' \
             $'time \\\ngit commit -m wip' \
             $'! \\\ngit commit -m wip' \
             $'# voir ; git commit -m "fix: cité"\ngit commit -m wip' \
             $'echo "a; git commit -m x"\ngit commit -m wip' \
             'echo ${a/ #/b}; git commit -m wip' \
             'echo ${a:-"x # y"} ; git commit -m wip' \
             'echo "${a:-l'"'"'idée}" ; git commit -m wip' \
             'echo $$'"'"'a\'"'"'; git commit -m wip' \
             'npm test 2>&1 | tail -1; git commit -m wip' ; do
    set +e; run_check "$bad"; rc=$?; set -e
    [[ "$rc" -eq 2 ]] || fail "hook Claude : vrai commit non jugé (code $rc) : $bad"
  done

  # Une panne du script n'est pas un refus : annoncée, elle ne bloque pas Claude. Le hook Git,
  # lui, refuse toujours un commit qu'il n'a pas pu contrôler.
  printf 'panne\n' > src/app.ts; git add src/app.ts
  printf '# Real\nsuivi\n' > .docs/features/back/real.worklog.md
  git add .docs/features/back/real.worklog.md
  for type in fix feat; do
    set +e
    out="$(jq -nc --arg c "git commit -m \"$type: x\"" '{tool_name:"Bash",tool_input:{command:$c}}' \
      | TMPDIR="$tmp/absent" bash .ai/scripts/check-commit-features.sh 2>&1)"; rc=$?
    set -e
    [[ "$rc" -eq 1 ]] || { echo "$out"; fail "hook Claude : panne ($type) rendue en code $rc au lieu de 1"; }
    grep -qF 'interrompu par une panne' <<<"$out" || { echo "$out"; fail "hook Claude : panne ($type) non annoncée"; }
    printf '%s: x\n' "$type" > panne.txt
    set +e; TMPDIR="$tmp/absent" bash .ai/scripts/check-commit-features.sh panne.txt >/dev/null 2>&1; rc=$?; set -e
    [[ "$rc" -eq 1 ]] || fail "hook Git : une panne ($type) doit refuser le commit (code $rc)"
  done
  set +e; TMPDIR="$tmp/absent" bash .ai/scripts/check-feature-freshness.sh --staged --strict >/dev/null 2>&1; rc=$?; set -e
  [[ "$rc" -eq 3 ]] || fail "contrôle des fiches : panne attendue en code 3 (reçu $rc)"
  # Un outil en panne (jq, grep) n'est pas un refus non plus, même s'il sort en 2.
  mkdir outils
  for tool in jq grep; do
    printf '#!/bin/sh\nexit 2\n' > "outils/$tool"; chmod +x "outils/$tool"
    set +e
    out="$(printf '%s' '{"tool_name":"Bash","tool_input":{"command":"git commit -m \"fix: x\""}}' \
      | PATH="$PWD/outils:$PATH" bash .ai/scripts/check-commit-features.sh 2>&1)"; rc=$?
    set -e
    rm "outils/$tool"
    [[ "$rc" -eq 1 ]] || { echo "$out"; fail "hook Claude : panne de $tool rendue en code $rc au lieu de 1"; }
  done
  rmdir outils
  # Index des fiches impossible à générer, sans cache : le hook Git refuse, il n'a rien contrôlé.
  mv .ai/scripts/build-feature-index.sh index.bak
  printf '#!/bin/bash\nexit 1\n' > .ai/scripts/build-feature-index.sh
  [[ ! -f .ai/.feature-index.json ]] || mv .ai/.feature-index.json cache.bak
  printf 'fix: x\n' > panne.txt
  set +e; bash .ai/scripts/check-commit-features.sh panne.txt >/dev/null 2>&1; rc=$?
  bash .ai/scripts/check-feature-freshness.sh --staged --warn >/dev/null 2>&1; rc_warn=$?; set -e
  [[ "$rc" -eq 1 && "$rc_warn" -eq 0 ]] || fail "index impossible : codes 1 et 0 attendus (reçu $rc et $rc_warn)"
  mv index.bak .ai/scripts/build-feature-index.sh
  [[ ! -f cache.bak ]] || mv cache.bak .ai/.feature-index.json
  # Un vrai manque reste un refus, et sa raison arrive sur stderr, seule sortie lue par Claude.
  git reset -q -- .docs
  set +e; bash .ai/scripts/check-feature-freshness.sh --staged --strict >/dev/null 2>&1; rc=$?
  out="$(jq -nc '{tool_name:"Bash",tool_input:{command:"git commit -m \"fix: x\""}}' \
    | bash .ai/scripts/check-commit-features.sh 2>&1 >/dev/null)"; rc_hook=$?
  set -e
  [[ "$rc" -eq 1 && "$rc_hook" -eq 2 ]] || fail "fiche manquante : codes 1 et 2 attendus (reçu $rc et $rc_hook)"
  grep -qF 'back/real' <<<"$out" || fail "hook Claude : refus sans raison sur stderr"
  rm .docs/features/back/real.worklog.md panne.txt
  git reset -q; git checkout -q -- src/app.ts

  # Régression P1 : un -m "..." valide contenant littéralement --message= ne
  # doit pas être mal-extrait par la branche --message= (ordre des elif).
  set +e; run_check 'git commit -m "fix: gérer --message=... et -F dans check-commit-features"'; rc=$?; set -e
  [[ "$rc" -eq 0 ]] || fail "-m \"...--message=...\" valide aurait dû être accepté (régression P1)"
)

# ─── Clé secrète de forme connue dans une ligne ajoutée (mode hook Git) ───
# Les fausses clés sont assemblées à l'exécution : ce fichier n'en contient aucune.
(
  cd "$tmp"
  git reset -q --hard
  printf 'fix: corriger\n' > msg.txt
  body='aB3dE6gH9jK2mN5pQ8rS7tU4vW6xY9zA3bC6'
  hook() { bash .ai/scripts/check-commit-features.sh msg.txt 2>&1; }
  staged_line() { printf '%s\n' "$1" > 'src/a b.txt'; git add -A src; }
  refused() { # <libellé> <ligne>
    staged_line "$2"
    if out="$(hook)"; then fail "clé $1 acceptée"; fi
    grep -qF 'src/a b.txt' <<<"$out" || fail "clé $1 : fichier non nommé"
    grep -qF 'EXAMPLE, FAKE ou xxxx' <<<"$out" || fail "clé $1 : remède absent"
    if grep -qF "$body" <<<"$out"; then fail "clé $1 : valeur réaffichée"; fi
  }
  accepted() { staged_line "$2"; out="$(hook)" || { echo "$out"; fail "$1 refusé à tort"; }; }
  refused AWS "id = AKIA""Q7RZ3MNB5VXC2LKJ"
  refused GitHub "x=\"ghp_$body\""
  refused 'GitHub fin' "x=github_""pat_${body:0:22}_$body${body:0:23}"
  refused GitLab "glpat-${body:0:20}"
  refused Anthropic "sk-ant-api03-$body$body$body"
  refused OpenAI "sk-proj-$body$body"
  refused Stripe "sk_""live_$body"
  refused Slack "xox""b-9876543210-9876543210-$body"
  # Une suite banale dans la valeur n'en fait pas un exemple.
  for run in abcd ABCD 0000 1234; do refused "contenant $run" "ghp_${body:0:16}$run${body:20}"; done
  refused 'vraie à côté d un exemple' "AKIAIOSFODNN7EXAMPLE ghp_$body"
  accepted 'texte ordinaire' 'Le token, le secret et la clé API sont lus dans ghp_ ou AKIA ; sk-learn, task-proj-x.'
  accepted 'exemple AWS' 'aws_access_key_id = AKIAIOSFODNN7EXAMPLE'
  accepted 'marqueur xxxx' "ghp_xxxx${body:4}"
  accepted 'mot plus long' "PRE_AKIA""Q7RZ3MNB5VXC2LKJ et AKIA""Q7RZ3MNB5VXC2LKJ9"
  accepted 'clé Google publique' "AIza${body:0:35}"
  accepted 'en-tête de clé privée' '-----BEGIN RSA PRIVATE KEY-----'
  grep -qF 'En-tête de clé privée' <<<"$out" || fail "en-tête de clé privée non signalé"

  # Seules les lignes ajoutées comptent : clé déjà présente, déplacée ou retirée.
  staged_line "ghp_$body"
  git commit -qm 'chore: clé déjà là'
  printf 'autre ligne\n' >> 'src/a b.txt'; git add -A src
  hook >/dev/null || fail "clé déjà présente : modification voisine refusée"
  git mv 'src/a b.txt' src/c.txt
  hook >/dev/null || fail "clé déjà présente : déplacement refusé"
  printf 'x\n' > src/c.txt; git add -A src
  hook >/dev/null || fail "retrait d'une clé refusé"
  git reset -q --hard
  # Une fusion rejoue un contenu déjà enregistré : signalé, pas refusé.
  git checkout -qb avec HEAD; staged_line "glpat-${body:0:20}"; git commit -qm 'chore: avec'
  git checkout -q -; printf 'y\n' > src/y.txt; git add -A src; git commit -qm 'chore: sans'
  git merge -q --no-ff --no-commit avec >/dev/null
  out="$(hook)" || { echo "$out"; fail "fusion d'une clé déjà enregistrée refusée"; }
  grep -qF 'commit rejoué contient déjà' <<<"$out" || fail "clé d'une fusion non signalée"
  # Une clé ajoutée pendant la résolution est refusée, même à côté des clés déjà là.
  printf 'sk_live_%s\n' "$body" >> src/y.txt; git add -A src
  if out="$(hook)"; then fail "clé ajoutée pendant une fusion acceptée"; fi
  grep -qF 'src/y.txt' <<<"$out" || fail "fusion : fichier fautif non nommé"
  grep -qF 'src/a b.txt' <<<"$out" && fail "fusion : fichier déjà enregistré nommé à tort"
  git merge --abort
  # Cherry-pick : même règle.
  git cherry-pick -n avec >/dev/null; git rev-parse avec > .git/CHERRY_PICK_HEAD
  hook >/dev/null || fail "cherry-pick d'une clé déjà enregistrée refusé"
  printf 'sk_live_%s\n' "$body" >> src/y.txt; git add -A src
  if hook >/dev/null; then fail "clé ajoutée pendant un cherry-pick acceptée"; fi
)
echo "  ✓ clé secrète : 13 refus, 7 lignes voisines acceptées, lignes ajoutées seulement, reprises Git comprises"

echo "✅ test-check-commit-features-relevance PASS"
