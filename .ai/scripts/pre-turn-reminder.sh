#!/bin/bash
# Pre-turn protocol reminder (ai_context).
#
# Injecte :
#   - le contenu statique de .ai/reminder.md
#   - la liste dynamique des features actives (par scope), filtrée par status
#   - en hook, jusqu'à trois fiches proches de la demande, chacune une seule fois
#     par session (context.prompt_candidates, 0 = désactivé)
#
# Source : .ai/.feature-index.json (compilé par build-feature-index.sh)
#
# Filtre par défaut : status ∈ {active, draft}. Override via AI_CONTEXT_SHOW_ALL_STATUS=1.
#
# Focus (graph-aware) :
#   AI_CONTEXT_FOCUS=<scope> ou --focus=<scope> limite l'inventaire au scope
#   demandé + ses voisins 1-hop (features en relation depends_on dans les deux
#   sens). Sur un mesh >100 features, gain ~5× en tokens.
#
# Usage :
#   pre-turn-reminder.sh                      # texte brut sur stdout
#   pre-turn-reminder.sh --format=json        # JSON pour Claude Code hookSpecificOutput
#   pre-turn-reminder.sh --focus=back         # focus scope back + 1-hop
#
# Debug : AI_CONTEXT_DEBUG=1 bash pre-turn-reminder.sh

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

require_cmd jq

format="text"
# Précédence focus : --focus=<scope> (plus bas) > AI_CONTEXT_FOCUS > context.default_focus
# de .ai/config.yml > aucun focus. read_config retombe sur "" sans yq ou sans clé.
focus="${AI_CONTEXT_FOCUS:-}"
if [[ -z "$focus" ]]; then
  focus="$(read_config 'context.default_focus' '' "$(cd "$script_dir/../.." && pwd)/.ai/config.yml")"
fi
for arg in "$@"; do
  case "$arg" in
    --format=*) format="${arg#--format=}" ;;
    --focus=*) focus="${arg#--focus=}" ;;
    text) format="text" ;;
    *) echo "Argument inconnu : $arg" >&2
       echo "Usage : $0 [--format=text|--format=json] [--focus=<scope>]" >&2
       exit 2 ;;
  esac
done
repo_root="$(cd "$script_dir/../.." && pwd)"
reminder_file="$script_dir/../reminder.md"
features_dir="$repo_root/$AI_CONTEXT_FEATURES_DIR"
index_file="$repo_root/.ai/.feature-index.json"
checked_file="$repo_root/.ai/.feature-index.checked"
inventory_limit=20

if [[ ! -f "$reminder_file" ]]; then
  echo "reminder.md introuvable : $reminder_file" >&2
  exit 1
fi

reminder=$(cat "$reminder_file")

# Hook UserPromptSubmit (délai 5 s) : reconstruction détachée si l'index est
# périmé, ancien index utilisé le temps qu'elle aboutisse (inventaire légèrement
# en retard plutôt qu'un hook tué avant publication, tour après tour).
ensure_index() {
  feature_index_refresh_bounded "$features_dir" "$index_file" "$checked_file" "$repo_root" "$script_dir" || true
  # Ancien index servi seulement s'il reste un JSON exploitable.
  feature_index_is_usable "$index_file"
}

# ─── Inventaire dynamique ───
feature_section=""
if [[ -d "$features_dir" ]]; then
  if ensure_index && [[ -f "$index_file" ]]; then
    visible=$(visible_statuses_jq)

    # Validation focus : si le scope demandé n'a aucune feature, ignorer + warn stderr
    if [[ -n "$focus" ]]; then
      has_focus=$(jq --arg f "$focus" '.features | map(select(.scope == $f)) | length' "$index_file")
      if [[ "$has_focus" -eq 0 ]]; then
        echo "⚠️  focus=$focus : aucune feature dans ce scope, focus ignoré" >&2
        focus=""
      fi
    fi

    # Inventaire : round-robin par scope sans focus ; focus éventuel + voisins 1-hop inchangé.
    feature_lines=$(jq -r --argjson v "$visible" --arg focus "$focus" --argjson limit "$inventory_limit" '
      def selected:
        (.features | map(select(.status as $s | $v | index($s)))) as $all
        | if $focus == "" then $all
          else
            ($all | map(select(.scope == $focus))) as $focused
            | ($focused | map(.scope + "/" + .id)) as $fkeys
            | ($focused | map(.depends_on // []) | add // []) as $deps_of_focus
            | $all | map(
                . as $f
                | ($f.scope + "/" + $f.id) as $key
                | select(
                    $f.scope == $focus
                    or (($deps_of_focus | index($key)) != null)
                    or (($f.depends_on // []) | any(. as $d | $fkeys | index($d)))
                  )
              )
          end;
      def round_robin($limit):
        sort_by(.scope, .id)
        | group_by(.scope) as $groups
        | ([$groups[] | length] | max // 0) as $max_group_size
        | [range(0; $max_group_size) as $rank
           | $groups[]
           | select(length > $rank)
           | .[$rank]][0:$limit];
      selected
      | (if $focus == "" then round_robin($limit) else . end)
      | group_by(.scope)[]
      | if $focus == "" then
          "  • " + (.[0].scope) + "/ : "
          + ([.[] | .id + " (" + .status + ")"] | join(", "))
        else
          "  • " + (.[0].scope) + "/ :"
          + ([.[]
               | "\n      - " + .id + " (" + .status + ")"
                 + (if ((.title // "") | length) > 0 then " — " + .title else "" end)
             ] | join(""))
        end
    ' "$index_file")

    total=$(jq '.features | length' "$index_file")
    visible_count=$(jq --argjson v "$visible" '.features | map(select(.status as $s | $v | index($s))) | length' "$index_file")
    hidden=$((total - visible_count))
    selected_count=$(jq --argjson v "$visible" --arg focus "$focus" '
      (.features | map(select(.status as $s | $v | index($s)))) as $all
      | if $focus == "" then $all
        else
          ($all | map(select(.scope == $focus))) as $focused
          | ($focused | map(.scope + "/" + .id)) as $fkeys
          | ($focused | map(.depends_on // []) | add // []) as $deps_of_focus
          | $all | map(
              . as $f
              | ($f.scope + "/" + $f.id) as $key
              | select(
                  $f.scope == $focus
                  or (($deps_of_focus | index($key)) != null)
                  or (($f.depends_on // []) | any(. as $d | $fkeys | index($d)))
                )
            )
        end
      | length
    ' "$index_file")
    omitted=0
    if [[ -z "$focus" && "$selected_count" -gt "$inventory_limit" ]]; then
      omitted=$((selected_count - inventory_limit))
    fi

    # Compter neighbors hors focus (pour hint)
    if [[ -n "$focus" ]]; then
      neighbors=$(jq --argjson v "$visible" --arg focus "$focus" '
        (.features | map(select(.status as $s | $v | index($s)))) as $all
        | ($all | map(select(.scope == $focus))) as $focused
        | ($focused | map(.scope + "/" + .id)) as $fkeys
        | ($focused | map(.depends_on // []) | add // []) as $deps_of_focus
        | $all | map(
            . as $f
            | ($f.scope + "/" + $f.id) as $key
            | select(
                $f.scope != $focus
                and ((($deps_of_focus | index($key)) != null)
                     or (($f.depends_on // []) | any(. as $d | $fkeys | index($d))))
              )
          ) | length
      ' "$index_file")
    fi

    header_suffix=""
    if [[ -n "$focus" ]]; then
      header_suffix=" (focus=$focus, +$neighbors voisin(s) 1-hop)"
    fi

    if [[ -n "$feature_lines" ]]; then
      feature_section=$'\n\n── Features actives'"$header_suffix"$' (lis le .md du scope primaire AVANT toute écriture) ──\n'
      feature_section+="$feature_lines"$'\n'
      if [[ $omitted -gt 0 ]]; then
        feature_section+="  ($omitted fiche(s) active(s) non affichée(s) — inventaire plafonné à $inventory_limit sans focus)"$'\n'
      fi
      if [[ $hidden -gt 0 ]]; then
        feature_section+="  ($hidden masquée(s) — status done/deprecated/archived. AI_CONTEXT_SHOW_ALL_STATUS=1 pour voir)"$'\n'
      fi
      if [[ $hidden -gt 0 || $omitted -gt 0 ]]; then
        feature_section+="  Retrouver une fiche masquée par intention : bash .ai/scripts/features-search.sh -- <mots>"$'\n'
      fi
      if [[ -n "$focus" ]]; then
        feature_section+="  (AI_CONTEXT_FOCUS vide pour voir tout le mesh)"$'\n'
      fi
    elif [[ $hidden -gt 0 ]]; then
      feature_section=$'\n\n── Features actives ──\n'
      feature_section+="  (aucune feature active — $hidden masquée(s) avec status done/deprecated/archived)"$'\n'
      feature_section+="  AI_CONTEXT_SHOW_ALL_STATUS=1 pour voir l'historique."$'\n'
    else
      feature_section=$'\n\n── Features actives ──\n  (aucune feature documentée — la 1ère tâche DOIT en créer une)\n'
    fi

  else
    # Premier lancement / cache supprimé : la reconstruction tourne en arrière-plan
    # (jamais dans ce hook, tué à 5 s). État explicite, pas un inventaire vide muet.
    feature_section=$'\n\n── Features actives ──\n  ⚠️ Index des fiches en cours de construction (premier lancement) : inventaire indisponible pour ce tour ; utilise `bash .ai/scripts/features-search.sh -- <mots>` (reconstruction synchrone) au besoin.\n'
  fi
fi

# Nudge aic-dev (workflow/aic-dev-skill) : une seule ligne. Le cockpit est
# optionnel ; la sonde directe garde donc la proposition disponible sans config.
# Aucune lecture de stdin ni de VCS. Retiré seulement si `.ai/modules.tsv` déclare absent le
# module « lots », qui porte aic-dev (core/noyau-et-modules) : le noyau seul ne cite pas un
# outil absent. Sans `_vcs.sh`, donc sans `module_installed`, le module vaut installé.
nudge_section=""
if ! declare -F module_installed >/dev/null || module_installed lots "$repo_root"; then
  nudge_section=$'\n── Lot cadré (fiche stricte, un scope) : proposer « Exécution : aic-dev (…) | en session (raison : …) » ; le go vaut accord pour ce choix. ──\n'
fi

# Hooks Git livrés mais inactifs dans cette copie (clone neuf, session distante) :
# les contrôles du commit et de l'envoi ne tourneraient pas. Un autre gestionnaire
# de hooks (core.hooksPath posé ailleurs, commit-msg déjà installé) n'est pas signalé.
hooks_section=""
if [[ -f "$repo_root/.githooks/commit-msg" ]] \
  && installed_hook="$(cd "$repo_root" && git rev-parse --git-path hooks/commit-msg 2>/dev/null)" \
  && ! (cd "$repo_root" && test -f "$installed_hook") \
  && [[ -z "$(git -C "$repo_root" config --get core.hooksPath 2>/dev/null || true)" ]]; then
  hooks_section=$'\n⚠️ Contrôles Git inactifs dans cette copie : commits et envois ne sont pas vérifiés. Activer : `git config core.hooksPath .githooks && chmod +x .githooks/*`.\n'
fi

full_reminder="${reminder}${feature_section}${nudge_section}${hooks_section}"

log_debug "reminder length : ${#full_reminder}"

# Warn si le contexte injecté dépasse le seuil configuré.
# .ai/config.yml → context.max_tokens_warn (int, 0 = désactivé). Défaut 0.
config_file="$repo_root/.ai/config.yml"
max_tokens_warn="$(read_config 'context.max_tokens_warn' '0' "$config_file")"
if [[ "$max_tokens_warn" =~ ^[0-9]+$ ]] && [[ "$max_tokens_warn" -gt 0 ]]; then
  approx_tokens=$(( ${#full_reminder} / 4 ))
  if [[ "$approx_tokens" -gt "$max_tokens_warn" ]]; then
    echo "⚠️  pre-turn-reminder : ~${approx_tokens} tokens (seuil ${max_tokens_warn} via context.max_tokens_warn). Considère AI_CONTEXT_FOCUS=<scope> ou passer des features en status: done." >&2
  fi
fi

# ─── Hook : identité de session, dédup du rappel, garde-fou de taille ───
# Lecture du JSON du hook (session_id, transcript_path) hors terminal, dans les deux
# formats : Claude (--format=json) et Codex (--format=text) passent tous deux ce JSON
# sur stdin (Codex 0.154 : session_id et transcript_path requis dans
# user-prompt-submit.command.input). `read -t` borne l'attente : un stdin ouvert mais
# muet ne bloque pas.
hook_session_id=""
hook_transcript=""
hook_prompt=""
if [[ ! -t 0 ]]; then
  hook_payload=""
  IFS= read -r -t 1 -d '' hook_payload || true
  if [[ -n "$hook_payload" ]]; then
    hook_session_id=$(printf '%s' "$hook_payload" | jq -r '.session_id // ""' 2>/dev/null || true)
    hook_transcript=$(printf '%s' "$hook_payload" | jq -r '.transcript_path // ""' 2>/dev/null || true)
    hook_prompt=$(printf '%s' "$hook_payload" | jq -r '.prompt // "" | if type == "string" then .[0:4000] else "" end' 2>/dev/null || true)
  fi
fi
session_dir=""
[[ -z "$hook_session_id" ]] || session_dir="$(session_state_dir "$repo_root" "$hook_session_id")"

emitted_reminder="$full_reminder"

# Dédup du rappel (active par défaut) : le texte complet part au premier tour puis tous les
# N tours, ou dès qu'il change ; entre-temps une ligne de rappel. Priorité :
# AI_CONTEXT_REMINDER_SESSION_DEDUP > context.reminder_session_dedup > true.
dedup_on="${AI_CONTEXT_REMINDER_SESSION_DEDUP:-$(read_config 'context.reminder_session_dedup' 'true' "$repo_root/.ai/config.yml")}"
if [[ "$dedup_on" == "true" || "$dedup_on" == "1" ]] && [[ -n "$session_dir" ]]; then
  full_every="$(read_config 'context.reminder_full_every' '10' "$repo_root/.ai/config.yml")"
  [[ "$full_every" =~ ^[0-9]+$ && "$full_every" -ge 1 ]] || full_every=10
  reminder_hash="$(printf '%s' "$full_reminder" | cksum | cut -d' ' -f1)"
  state_file="$session_dir/pre-turn.state"
  prev_hash=""; prev_count=0
  [[ -f "$state_file" ]] && read -r prev_hash prev_count < "$state_file" || true
  [[ "$prev_count" =~ ^[0-9]+$ ]] || prev_count=0
  if [[ "$prev_hash" == "$reminder_hash" && $((prev_count + 1)) -lt "$full_every" ]]; then
    emitted_reminder="🚨 ai_context — règles dures et inventaire inchangés depuis l'injection complète de cette session (rappel court, texte entier tous les ${full_every} tours) : lire .ai/index.md avant d'agir, un scope par tâche, preuves avant affirmations, restitution en langue simple. Détail : .ai/reminder.md."
    printf '%s %s\n' "$reminder_hash" $((prev_count + 1)) > "$state_file" 2>/dev/null || true
  else
    printf '%s 0\n' "$reminder_hash" > "$state_file" 2>/dev/null || true
  fi
fi

# Fiches proches de la demande (core/feature-intent-retrieval) : l'inventaire ne
# montre que des noms ; ici les mots de la demande désignent les fiches à lire.
# Au moins deux mots trouvés et un score suffisant, sinon silence. Une commande
# (`/…`) ou un message technique (`<…`) n'est pas une demande.
near_limit="$(read_config 'context.prompt_candidates' '3' "$repo_root/.ai/config.yml")"
[[ "$near_limit" =~ ^[0-9]$ ]] || near_limit=3
if [[ "$near_limit" -gt 0 && -n "$hook_prompt" && "$hook_prompt" != [/\<]* && -f "$script_dir/_features-near.sh" ]] \
  && feature_index_is_usable "$index_file"; then
  # shellcheck source=_features-near.sh
  # Ajout facultatif : un fichier abîmé ne doit pas faire perdre tout le rappel.
  # `set +e` : sous Bash 3.2 (macOS), une erreur de syntaxe dans le fichier chargé
  # arrête tout le script malgré un `||`.
  set +e
  . "$script_dir/_features-near.sh" 2>/dev/null
  near_rc=$?
  set -e
  [[ "$near_rc" -eq 0 ]] || features_near() { :; }
  near_shown=$'\n'
  near_file="${session_dir:+$session_dir/near-shown}"
  [[ -z "$near_file" || ! -f "$near_file" ]] || near_shown+="$(cat "$near_file" 2>/dev/null || true)"$'\n'
  near_section=""
  near_count=0
  while IFS=$'\t' read -r near_key near_path _ near_title near_score _; do
    # Score en millièmes, sans calcul décimal : 1,6 au moins (seuil réglé sur
    # l'historique de ce dépôt).
    near_score="${near_score%%.*}${near_score#*.}"
    [[ "$near_score" =~ ^[0-9]+$ && "$((10#$near_score))" -ge 1600 ]] || continue
    [[ "$near_shown" != *$'\n'"$near_key"$'\n'* ]] || continue
    near_count=$((near_count + 1))
    [[ "$near_count" -le "$near_limit" ]] || break
    near_section+="  • $near_key — $near_title ($near_path)"$'\n'
    [[ -z "$near_file" ]] || printf '%s\n' "$near_key" >> "$near_file" 2>/dev/null || true
  done < <(features_near "$index_file" "$repo_root" "$hook_prompt" $((near_limit + 6)) '["active","draft","done","planned"]' 2 || true)
  if [[ -n "$near_section" ]]; then
    emitted_reminder+=$'\n── Fiches proches de la demande (trouvées par ses mots, à confirmer ; lire celles qui la concernent) ──\n'"${near_section%$'\n'}"
  fi
fi

# Garde-fou de taille de session : une ligne quand le contexte dépasse le seuil,
# puis seulement à chaque palier suivant. Aucun coût sous le seuil.
# context.session_warn_tokens (0 = désactivé, défaut 250000) ; palier 50000.
warn_at="$(read_config 'context.session_warn_tokens' '250000' "$repo_root/.ai/config.yml")"
if [[ "$warn_at" =~ ^[0-9]+$ && "$warn_at" -gt 0 && -n "$hook_transcript" ]]; then
  ctx_tokens="$(session_context_tokens "$hook_transcript")"
  if [[ "$ctx_tokens" -ge "$warn_at" ]]; then
    band=$((ctx_tokens / 50000)); last_band=0
    [[ -z "$session_dir" || ! -f "$session_dir/ctx-band" ]] || read -r last_band < "$session_dir/ctx-band" || true
    [[ "$last_band" =~ ^[0-9]+$ ]] || last_band=0
    if [[ "$band" -gt "$last_band" ]]; then
      # La procédure citée vient du module « procedures » : sans lui, l'alerte se suffit.
      relais_ref=""
      if ! declare -F module_installed >/dev/null || module_installed procedures "$repo_root"; then
        relais_ref=" (contenu et règles : .ai/workflows/feature-handoff.md, section « Relais de session longue »)"
      fi
      emitted_reminder+=$'\n'"⚠️ Contexte de session ≈ $((ctx_tokens / 1000)) k jetons (seuil $((warn_at / 1000)) k) : chaque requête relit tout cet historique. Termine l'étape en cours, puis finis cette réponse par un prompt de reprise autonome dans un bloc à copier, pour continuer dans une session neuve ; si un processus de fond, un agent ou une relecture tourne encore, attends sa fin et rends le verdict avant ce prompt$relais_ref. Ne change jamais de session sans accord."
      [[ -z "$session_dir" ]] || printf '%s\n' "$band" > "$session_dir/ctx-band" 2>/dev/null || true
    fi
  fi
fi

case "$format" in
  json)
    jq -n --arg ctx "$emitted_reminder" '{
      hookSpecificOutput: {
        hookEventName: "UserPromptSubmit",
        additionalContext: $ctx
      }
    }'
    ;;
  text)
    echo "$emitted_reminder"
    ;;
  *)
    echo "Format inconnu : $format" >&2
    echo "Usage : $0 [--format=text|--format=json] [--focus=<scope>]" >&2
    exit 2
    ;;
esac
