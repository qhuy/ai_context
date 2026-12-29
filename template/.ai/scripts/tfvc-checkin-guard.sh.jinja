#!/bin/bash
# tfvc-checkin-guard.sh — Hook PreToolUse(Bash|PowerShell) d'un projet TFVC : barrière avant archivage.
#
# TFVC n'a pas de hook à l'archivage. Quand Claude s'apprête à lancer `tf checkin`, ce hook appelle
# `check-delivery-barrier.sh pre-checkin` sur les changements en attente. Branché seulement dans un
# projet rendu avec `vcs_provider` tfvc ou auto.
#
#   rien ne manque, ou barrière éteinte   aucune sortie, la commande suit son cours
#   réglage « signale » (défaut)          la commande n'est jamais empêchée ; ce qui manque part par
#                                         `systemMessage` (affiché à l'utilisateur) et par
#                                         `additionalContext` (lu par Claude avec le résultat de la
#                                         commande, donc après l'archivage)
#   réglage « refuse »                    refus par `permissionDecision: deny` ; Claude lit la raison
#   barrière absente, en panne ou au-delà de 90 s   signalé ; refusé seulement sous « refuse »
#
# Reconnus : `tf checkin` et ses alias `ci`, `commit`, `submit`, avec `vc`, un chemin, une extension
# (.exe, .cmd, .bat) ou des options ; après `cd … &&`, une affectation, ou les préfixes `sudo`, `env`,
# `time`, `timeout`, `nice`, `nohup`, `command`, `exec`, `xargs`, `winpty`, `call`, avec leurs options
# et leurs arguments (`sudo -u build`, `env -u X`, `timeout -s TERM 60`, `xargs -I{}`) ; dans `$(…)`,
# `bash -c "…"`, `cmd /c "…"`, `powershell -Command "…"`. Après un préfixe, tout mot jusqu'à `tf` est
# pris pour une option : `timeout 60 echo tf checkin` est signalé à tort, plutôt qu'un archivage manqué.
# Non reconnus : un script, un alias ou une variable qui cache la commande, le texte d'un heredoc
# donné à un interpréteur, un autre outil (Visual Studio, MSBuild). Un texte cité ou un message qui
# contient seulement ces mots n'est pas une commande.
# Analyse en panne (code d'erreur, issue inconnue) ou dossier du projet introuvable : traité comme une
# panne de la barrière, jamais comme « pas d'archivage ».
#
# Barrière en panne : le réglage est lu comme dans .githooks/pre-push (_lib.sh, puis project_config_scalar, code
# regardé). S'il ne se lit pas (fichier de configuration illisible, _lib.sh absent ou cassé), l'archivage est
# refusé, quel que soit le projet : dans le doute, refus.
# ai_context ne branche aucun hook Codex avant commande (`.codex/hooks.json` : UserPromptSubmit et Stop) :
# sous Codex, `aic.sh ship` affiche la même barrière.

set -uo pipefail

[[ -t 0 ]] && exit 0
payload="$(cat)"
# Tri sans processus : la plupart des commandes s'arrêtent ici.
shopt -s nocasematch
case "$payload" in *tf*checkin*|*tf*ci*|*tf*commit*|*tf*submit*) ;; *) exit 0 ;; esac
shopt -u nocasematch

# Un jq natif Windows (Git Bash) termine ses lignes par CRLF : `-b` les rend telles quelles. Sans lui,
# l'outil lu serait « Bash\r » et aucun archivage ne serait contrôlé.
case "${OSTYPE:-}" in msys*|cygwin*) jq() { command jq -b "$@"; } ;; esac
if decoded="$(printf '%s\n' "$payload" | jq -r '(.tool_name // ""), (.tool_input.command // "")' 2>/dev/null)"; then
  tool="${decoded%%$'\n'*}"
  command_text="${decoded#*$'\n'}"
else
  # Sans jq : lecture sommaire du champ `command`, jusqu'au premier guillemet non échappé.
  tool=Bash
  case "$payload" in *'"PowerShell"'*) tool=PowerShell ;; esac
  command_text="${payload#*\"command\":}"
  command_text="${command_text#*\"}"
  command_text="${command_text//\\\\/$'\001'}"
  command_text="${command_text//\\\"/$'\002'}"
  command_text="${command_text%%\"*}"
  command_text="${command_text//\\n/$'\n'}"
  command_text="${command_text//\\t/ }"
  command_text="${command_text//$'\002'/\"}"
  command_text="${command_text//$'\001'/\\}"
fi
case "$tool" in Bash) powershell=0 ;; PowerShell) powershell=1 ;; *) exit 0 ;; esac

# Écrit « archivage » ou « rien » si la commande lance, ou non, un archivage TFVC ; toute autre issue est
# une panne de l'analyse. Lit les mots comme l'interpréteur (guillemets, séparateurs, commentaires,
# heredocs), pour ne pas prendre un texte cité pour une commande. Texte passé par un tube : aucun fichier
# temporaire.
is_checkin() {
  printf '%s\n' "$1" | LC_ALL=C awk -v ps="$powershell" '
    { text = text $0 "\n" }
    END { T = text; P = 1; N = length(T); parse(""); print (found ? "archivage" : "rien") }

    function flush(words, n) { if (n > 0) judge(words, n); return 0 }

    function parse(close_char,   c, two, word, open, n, words, skip, docs, i, start) {
      n = 0; word = ""; open = 0; skip = 0; docs = 0
      while (P <= N && !found) {
        c = substr(T, P, 1); two = substr(T, P, 2)
        if (close_char != "" && c == close_char) { P++; if (open && !skip) words[++n] = word; flush(words, n); return }
        if (c == "\\" && !ps || c == "`" && ps) {
          if (substr(T, P + 1, 1) != "\n") { word = word substr(T, P + 1, 1); open = 1 }
          P += 2; continue
        }
        if (ps && (two == "@\047" || two == "@\"")) {   # here-string PowerShell
          i = index(substr(T, P + 2), "\n" substr(two, 2, 1) "@")
          P = i ? P + 2 + i + 2 : N + 1; word = word "?"; open = 1; continue
        }
        if (c == "\047") {
          i = index(substr(T, P + 1), c)
          if (!i) { P = N + 1; continue }
          word = word substr(T, P + 1, i - 1); open = 1; P += i + 1; continue
        }
        if (c == "\"") { P++; word = word quoted(); open = 1; continue }
        if (substr(T, P, 3) == "$((") {
          i = index(substr(T, P), "))"); P = i ? P + i + 1 : N + 1; word = word "?"; open = 1; continue
        }
        if (two == "$(") { P += 2; parse(")"); word = word "?"; open = 1; continue }
        if (c == "`") { P++; parse("`"); word = word "?"; open = 1; continue }
        if (c == "#" && !open) { while (P <= N && substr(T, P, 1) != "\n") P++; continue }
        if (c == "<" || c == ">") {
          if (open && !skip && word !~ /^[0-9]+$/) words[++n] = word
          word = ""; open = 0; skip = 1
          if (substr(T, P, 3) == "<<<") { P += 3; continue }
          if (two == "<<" && !ps) {
            P += 2; if (substr(T, P, 1) == "-") P++
            while (substr(T, P, 1) ~ /[ \t]/) P++
            start = P; while (P <= N && substr(T, P, 1) !~ /[ \t\n;&|()<>]/) P++
            docs++; D[close_char, docs] = substr(T, start, P - start)
            gsub(/["\047\\]/, "", D[close_char, docs]); skip = 0; continue
          }
          P++; while (substr(T, P, 1) ~ /[>&|]/) P++
          continue
        }
        if (c ~ /[ \t\r]/) { if (open) { if (!skip) words[++n] = word; skip = 0 } word = ""; open = 0; P++; continue }
        if (c ~ /[\n;&|()]/) {
          if (open && !skip) words[++n] = word
          word = ""; open = 0; skip = 0; n = flush(words, n); P++
          if (c == "\n") for (i = 1; i <= docs; i++) skip_heredoc(D[close_char, i])
          if (c == "\n") docs = 0
          if (c == "(") parse(")")
          continue
        }
        word = word c; open = 1; P++
      }
      if (open && !skip) words[++n] = word
      flush(words, n)
    }

    function quoted(   c, next_char, out) {   # après le guillemet ouvrant
      while (P <= N && !found) {
        c = substr(T, P, 1)
        if (c == "\"") { P++; return out }
        if (c == "\\" && !ps) {
          next_char = substr(T, P + 1, 1)
          out = out (next_char ~ /["\\$`]/ ? "" : c) next_char; P += 2; continue
        }
        if (c == "`" && ps) { out = out substr(T, P + 1, 1); P += 2; continue }
        if (substr(T, P, 2) == "$(") { P += 2; parse(")"); out = out "?"; continue }
        if (c == "`") { P++; parse("`"); out = out "?"; continue }
        out = out c; P++
      }
      return out
    }

    function skip_heredoc(mark,   i, line) {
      while (P <= N) {
        i = index(substr(T, P), "\n")
        if (!i) { P = N + 1; return }
        line = substr(T, P, i - 1); P += i; sub(/^\t+/, "", line); sub(/\r$/, "", line)
        if (line == mark) return
      }
    }

    function base_name(word,   b) { b = tolower(word); sub(/^.*[\/\\]/, "", b); sub(/\.(exe|cmd|bat)$/, "", b); return b }
    function is_runner(word,   b) { b = base_name(word); return b == "tf" || b ~ /^(bash|sh|zsh|dash|eval|cmd|powershell|pwsh)$/ }

    function judge(words, n,   i, base, prefixed, rest, keep_T, keep_P, keep_N, keep_ps) {
      for (i = 1; i <= n; i++) {
        if (words[i] ~ /^[A-Za-z_][A-Za-z0-9_]*\+?=/) continue
        if (words[i] ~ /^(if|then|else|elif|do|while|until|!|\{)$/) continue
        if (words[i] ~ /^(sudo|env|command|exec|builtin|nohup|time|timeout|nice|xargs|winpty|call)$/) { prefixed = 1; continue }
        # Après un préfixe, tout mot autre que `tf` ou un interpréteur est pris pour une option ou son
        # argument (`sudo -u build`, `timeout -s TERM 60`) : dans le doute, archivage reconnu.
        if (prefixed && !is_runner(words[i])) continue
        break
      }
      if (i > n) return
      base = base_name(words[i])
      if (base == "tf") {
        for (i++; i <= n && (words[i] ~ /^[-\/]/ || tolower(words[i]) == "vc"); i++) ;
        if (i <= n && tolower(words[i]) ~ /^(checkin|ci|commit|submit)$/) found = 1
      } else if (base ~ /^(bash|sh|zsh|dash|eval|cmd|powershell|pwsh)$/ && depth < 4) {
        for (i++; i <= n && words[i] ~ /^(-|\/+[A-Za-z]$)/; i++) ;
        for (; i <= n; i++) rest = rest " " words[i]
        keep_T = T; keep_P = P; keep_N = N; keep_ps = ps
        T = rest "\n"; P = 1; N = length(T); ps = (base ~ /^(cmd|powershell|pwsh)$/ || (ps && base == "eval")); depth++
        parse("")
        T = keep_T; P = keep_P; N = keep_N; ps = keep_ps; depth--
      }
    }
  '
}
analysis="$(is_checkin "$command_text")"; analysis_rc=$?
[[ "$analysis_rc" -eq 0 && "$analysis" == rien ]] && exit 0
rc=1
report=""
# Panne de l'analyse : un archivage est possible, la panne rejoint celle de la barrière plus bas.
[[ "$analysis_rc" -eq 0 && "$analysis" == archivage ]] \
  || report="BARRIERE: analyse de la commande en panne (code $analysis_rc) ; un archivage n'est pas exclu."

cd "$(dirname "${BASH_SOURCE[0]}")/../.." \
  || report="${report:+$report$'\n'}BARRIERE: dossier du projet introuvable ; la barrière n'a pas pu être lancée."

json_text() { # chaîne JSON, sous le plafond de 10 000 caractères de Claude Code
  local text="${1:0:6000}"
  text="${text//\\/\\\\}"
  text="${text//\"/\\\"}"
  text="${text//$'\n'/\\n}"
  text="$(printf '%s' "$text" | LC_ALL=C tr '\000-\037' ' ')"
  printf '"%s"' "$text"
}

limit="${AIC_TFVC_GUARD_SECONDS:-90}"   # sous le délai du hook (120 s) : au-delà, Claude laisserait passer
if [[ -z "$report" ]] && out="$(mktemp "${TMPDIR:-/tmp}/aic-archivage.XXXXXX" 2>/dev/null)"; then
  bash .ai/scripts/check-delivery-barrier.sh pre-checkin > "$out" 2>&1 < /dev/null &
  barrier_pid=$!
  ( trap 'kill "$nap" 2>/dev/null; exit 0' TERM
    sleep "$limit" & nap=$!; wait "$nap"; kill "$barrier_pid" 2>/dev/null ) > /dev/null 2>&1 < /dev/null &
  watchdog=$!
  rc=0; wait "$barrier_pid" 2>/dev/null || rc=$?
  kill "$watchdog" 2>/dev/null
  wait "$watchdog" 2>/dev/null   # sans lui, Bash 3.2 annonce parfois « Terminated » sur la sortie d'erreur
  report="$(cat "$out")"
  rm -f "$out"
fi

if [[ "$rc" -ne 0 && "$rc" -ne 10 ]]; then
  # Réglage lu comme dans .githooks/pre-push : une affectation seule, dont le code est regardé. Sa sortie
  # d'erreur (le fichier illisible) est gardée pour la raison du refus, seule lue par Claude.
  # shellcheck source=/dev/null
  read_out="$( { setting="$(. .ai/scripts/_lib.sh && project_config_scalar delivery barrier)"
                 printf '\n@@%s@@%s' "$?" "$setting"; } 2>&1 )"
  read_tail="${read_out##*$'\n'@@}"
  setting_rc="${read_tail%%@@*}"
  setting="${read_tail#*@@}"
  read_err="${read_out%$'\n'@@*}"
  read_err="${read_err%$'\n'}"
  if [[ "$setting_rc" != 0 ]]; then
    report="${report:+$report$'\n'}${read_err:+$read_err$'\n'}BARRIERE: indisponible (code $rc) et réglage delivery.barrier illisible ; archivage refusé."
    report="$report"$'\n'"   Réparer : rendre lisibles .ai/scripts/_lib.sh et le fichier de configuration nommés ci-dessus, puis relancer l'archivage."
    report="$report"$'\n'"   Aucun passage n'est prévu depuis Claude : tant que le réglage ne se lit pas, la barrière ne peut pas juger."
    rc=10
  fi
fi
if [[ "$rc" -ne 0 && "$rc" -ne 10 ]]; then
  case "$setting" in eteinte|éteinte) exit 0 ;; esac
  if [[ "$setting" == refuse ]]; then
    report="${report:+$report$'\n'}BARRIERE: indisponible (code $rc) ; archivage refusé (delivery.barrier: refuse). Lancer « bash .ai/scripts/check-delivery-barrier.sh check --staged » pour voir la panne et la corriger, puis relancer l'archivage."
    rc=10
  else
    report="${report:+$report$'\n'}BARRIERE: indisponible (code $rc) ; l'archivage continue, sans ligne au journal. Voir la panne : bash .ai/scripts/check-delivery-barrier.sh check --staged"
    rc=0
  fi
fi
if [[ "$rc" -eq 10 ]]; then
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":%s}}\n' "$(json_text "$report")"
elif [[ -n "$report" ]]; then
  printf '{"systemMessage":%s,"hookSpecificOutput":{"hookEventName":"PreToolUse","additionalContext":%s}}\n' \
    "$(json_text "$report")" \
    "$(json_text "Barrière de livraison avant archivage TFVC ; la commande n'est pas empêchée. Rapporter ces lignes à l'utilisateur :"$'\n'"$report")"
fi
exit 0
