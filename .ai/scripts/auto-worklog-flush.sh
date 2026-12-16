#!/bin/bash
# auto-worklog-flush.sh — Hook Stop (fin de tour Claude).
#
# Lit .ai/.session-edits.log (JSONL), groupe par feature, append UNE entrée
# au worklog de chaque feature affectée, puis efface le log. Idempotent (log vide = no-op).
#
# Auto-update factuel uniquement :
#   - worklog : ligne "Fichiers modifiés: <liste>"
# NE bump PAS progress.updated (anti-churn de date — cf. NOTE plus bas et l'audit
# quality/doc-freshness U4). Ne touche JAMAIS phase / step / blockers / resume_hint / status.
# Pour ces champs : auto-progress.sh (transition de phase) ou .ai/workflows/feature-update.md.
#
# Une feature au worklog scellé (status hors draft/planned/active) n'est jamais journalisée
# (cf. .ai/workflows/feature-done.md § NON-NEGOTIABLE ; réouverture via feature-update.md).
# Statut lu dans la fiche (source de vérité), repli sur l'index si absent,
# scellé par défaut (fail-closed) si les deux sont illisibles.
#
# Silencieux et best-effort.

set -uo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

repo_root="$(cd "$script_dir/../.." && pwd)"
log_file="$repo_root/.ai/.session-edits.log"
index_file="$repo_root/.ai/.feature-index.json"
docs_log="$repo_root/.ai/.session-docs.log"

# Anti-churn : features documentées manuellement ce tour (marquées par
# auto-worklog-log.sh). Le flush n'ajoute PAS de bloc auto redondant pour elles ;
# le filet de sécurité reste actif pour les features éditées en code sans doc.
documented=""
[[ -f "$docs_log" ]] && documented="$(sort -u "$docs_log" 2>/dev/null)"

[[ ! -s "$log_file" ]] && { rm -f "$docs_log" 2>/dev/null; exit 0; }
[[ ! -f "$index_file" ]] && { rm -f "$docs_log" 2>/dev/null; exit 0; }

timestamp=$(date +"%Y-%m-%d %H:%M")

# Grouper log par feature : feature -> liste fichiers (uniques)
# jq : slurpfile lit tout le fichier JSONL comme array
features=$(jq -rs 'group_by(.feature) | .[] | .[0].feature' "$log_file" 2>/dev/null | sort -u)
[[ -z "$features" ]] && { : > "$log_file"; rm -f "$docs_log" 2>/dev/null; exit 0; }

while IFS= read -r key; do
  [[ -z "$key" ]] && continue

  # Anti-churn : feature déjà documentée manuellement ce tour → pas de bloc auto.
  if [[ -n "$documented" ]] && printf '%s\n' "$documented" | grep -qxF "$key"; then
    continue
  fi

  # Liste unique des fichiers modifiés pour cette feature
  files=$(jq -rs --arg k "$key" '[.[] | select(.feature == $k) | .file] | unique | .[]' "$log_file" 2>/dev/null)
  [[ -z "$files" ]] && continue

  # Résoudre path de la feature depuis l'index
  feature_path=$(jq -r --arg k "$key" '.features[] | select(.scope + "/" + .id == $k) | .path' "$index_file" 2>/dev/null)
  [[ -z "$feature_path" || ! -f "$repo_root/$feature_path" ]] && continue

  # Worklog scellé (status hors draft/planned/active) : ne pas journaliser (cf.
  # .ai/workflows/feature-done.md § NON-NEGOTIABLE ; réouverture via feature-update.md).
  # Statut lu en priorité dans la fiche (source de vérité, cf.
  # core/feature-index-cache) ; repli sur l'index (cache, potentiellement
  # périmé) seulement si la clé est ABSENTE (état 1) ; clé présente mais vide (état 0)
  # ⇒ hors énumération ; fiche illisible (2) ou clé dupliquée (3) ⇒ scellée (fail-closed).
  st=0; feature_frontmatter_key_state "$repo_root/$feature_path" status || st=$?
  case "$st" in
    0) status="$(feature_frontmatter_scalar "$repo_root/$feature_path" status)" ;;   # présente : sa valeur fait foi, même vide
    1) status=$(jq -r --arg k "$key" '.features[] | select(.scope + "/" + .id == $k) | .status' "$index_file" 2>/dev/null) ;;   # absente : repli cache
    *) status="<indeterminable:$st>" ;;                                                # illisible (2) ou dupliquée (3) : scellée
  esac
  if [[ "$status" != "draft" && "$status" != "planned" && "$status" != "active" ]]; then
    log_debug "auto-worklog-flush skip $key : worklog scellé (status=${status:-vide})"
    continue
  fi

  id="${key##*/}"
  worklog="$repo_root/$(dirname "$feature_path")/$id.worklog.md"

  # Re-lecture du statut juste avant l'écriture : réduit la fenêtre avec une
  # clôture concurrente (autre processus). Limite résiduelle documentée dans la
  # fiche : pas de verrou inter-processus, la garantie vaut par session.
  st=0; feature_frontmatter_key_state "$repo_root/$feature_path" status || st=$?
  case "$st" in
    0) status="$(feature_frontmatter_scalar "$repo_root/$feature_path" status)" ;;
    1) : ;;                                    # absente : la valeur déjà résolue reste valable
    *) status="<indeterminable:$st>" ;;        # illisible ou dupliquée entre-temps : scellée
  esac
  if [[ "$status" != "draft" && "$status" != "planned" && "$status" != "active" ]]; then
    log_debug "auto-worklog-flush skip $key : fiche scellée entre lecture et écriture (status=$status)"
    continue
  fi

  # Append au worklog (créé si absent)
  if [[ ! -f "$worklog" ]]; then
    printf '# Worklog — %s\n\n' "$key" > "$worklog"
  fi
  {
    printf '\n## %s — auto\n' "$timestamp"
    printf -- '- Fichiers modifiés :\n'
    while IFS= read -r f; do
      [[ -n "$f" ]] && printf -- '  - %s\n' "$f"
    done <<< "$files"
  } >> "$worklog"

  # NOTE (workflow/auto-worklog — fix churn date) : le flush ne bumpe PLUS
  # progress.updated dans le frontmatter. Bumper la date à chaque flush créait
  # des "commits juste pour changer la date" sur toutes les features couvrant un
  # fichier touché (treadmill, cf. quality/doc-freshness audit U4). `updated:`
  # n'est désormais stampé que sur événement significatif : transition de phase
  # (auto-progress.sh) ou édit manuel (.ai/workflows/feature-update.md). Le worklog
  # append ci-dessus reste la trace réelle, sans churn de frontmatter.
done <<< "$features"

# Rebuild index pour que `.ai/workflows/feature-resume.md` reflète les nouveaux updated
# Seulement si l'index est périmé (contrôle complet : dates, liste et empreinte
# du contenu des fiches) : un index frais serait reconstruit à l'identique, et
# sous Git Bash une reconstruction dépasse à elle seule le délai du hook Stop.
if ! feature_index_is_fresh "$repo_root/$AI_CONTEXT_FEATURES_DIR" "$index_file" \
  "$repo_root/.ai/.feature-index.checked" "$repo_root"; then
  bash "$script_dir/build-feature-index.sh" --write >/dev/null 2>&1 || true
fi

# Préserve la trace pour auto-progress.sh (chaîné après dans le hook Stop).
# auto-progress.sh la consomme puis la vide. Si ce script n'est pas activé,
# .session-edits.flushed ne grossit pas car PostToolUse n'écrit que dans
# .session-edits.log (recréé propre au prochain edit).
mv "$log_file" "$repo_root/.ai/.session-edits.flushed" 2>/dev/null || : > "$log_file"
rm -f "$docs_log" 2>/dev/null || true

exit 0
