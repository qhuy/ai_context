#!/bin/bash
# auto-progress.sh — Hook Stop (chaîné après auto-worklog-flush.sh).
#
# Détecte les transitions de phase légitimes et les applique au frontmatter
# des features touchées dans la session.
#
# V1 — heuristique conservatrice : SEULE la transition `spec → implement` est
# appliquée. Critère :
#   - feature en `progress.phase: spec`
#   - au moins 1 fichier matché a été édité dans la session, hors dossier des
#     fiches (<docs_root>/features : fiche, worklog, checkpoint, annexes) et
#     hors documentation sous docs_root (opt-out :
#     progress.auto_transitions.docs_count_as_edit), cf. is_implementation_edit
#
# `implement → review` et `review → done` restent manuels (override via /aic),
# pour éviter les faux positifs (le hook Stop ne sait pas si les tests ont été
# lancés ce tour).
#
# Snapshot avant chaque transition dans .ai/.progress-history.jsonl (append-only,
# 50 dernières entrées gardées) pour permettre /aic undo plus tard.
#
# Silencieux et best-effort : ne bloque jamais. Lit le state via les fichiers
# (auto-worklog-flush.sh vient de tourner et a déplacé .session-edits.log
# vers .session-edits.flushed, qu'on consomme puis vide).

set -uo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

repo_root="$(cd "$script_dir/../.." && pwd)"
index_file="$repo_root/.ai/.feature-index.json"
trace_file="$repo_root/.ai/.session-edits.flushed"
history_file="$repo_root/.ai/.progress-history.jsonl"
config_file="$repo_root/.ai/config.yml"

# Opt-out via .ai/config.yml : progress.auto_transitions.spec_to_implement.
# Défaut = true (V1). Repassez à `false` pour désactiver l'auto-progression.
if [[ "$(read_config 'progress.auto_transitions.spec_to_implement' 'true' "$config_file")" == "false" ]]; then
  log_debug "auto-progress désactivé via config.yml"
  exit 0
fi

[[ ! -f "$index_file" ]] && exit 0
[[ ! -s "$trace_file" ]] && exit 0
command -v jq >/dev/null 2>&1 || exit 0

today=$(date +%Y-%m-%d)
ts=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

# Collecte les features touchées dans le tour qui vient de finir
features_touched=$(jq -rs 'group_by(.feature) | .[] | .[0].feature' "$trace_file" 2>/dev/null | sort -u)
[[ -z "$features_touched" ]] && exit 0

mkdir -p "$(dirname "$history_file")"

while IFS= read -r key; do
  [[ -z "$key" ]] && continue

  # Extraire phase et path actuels depuis l'index (rebuild fait par flush)
  IFS=$'\t' read -r feature_path current_phase current_status <<< "$(
    jq -r --arg k "$key" '
      .features[]
      | select(.scope + "/" + .id == $k)
      | [.path, (.progress.phase // ""), .status]
      | @tsv
    ' "$index_file" 2>/dev/null
  )"
  [[ -z "$feature_path" || ! -f "$repo_root/$feature_path" ]] && continue

  # Signature de la fiche AVANT toute lecture : statut, phase et contenu patché
  # dérivent d'un état que l'on re-vérifie juste avant l'écriture (`cksum`) ; si un
  # autre processus a modifié la fiche entre-temps (clôture concurrente), l'écriture
  # est refusée. Limite résiduelle : pas de verrou inter-processus.
  feature_sig="$(cksum < "$repo_root/$feature_path" 2>/dev/null)"

  # Worklog scellé (status hors draft/planned/active) : ne jamais patcher le frontmatter
  # ni appender le worklog (cf. .ai/workflows/feature-done.md § NON-NEGOTIABLE).
  # Statut lu en priorité dans la fiche (source de vérité, cf.
  # core/feature-index-cache) ; repli sur l'index seulement si la clé est ABSENTE
  # (état 1) ; présente mais vide ⇒ hors énumération ; fiche illisible ou clé
  # dupliquée ⇒ scellée (fail-closed), jamais de repli.
  st=0; feature_frontmatter_key_state "$repo_root/$feature_path" status || st=$?
  case "$st" in
    0) status="$(feature_frontmatter_scalar "$repo_root/$feature_path" status)" ;;   # présente : fait foi, même vide
    1) status="$current_status" ;;                                                    # absente : repli index
    *) status="<indeterminable:$st>" ;;                                               # illisible / dupliquée : scellée
  esac
  if [[ "$status" != "draft" && "$status" != "planned" && "$status" != "active" ]]; then
    log_debug "auto-progress skip $key : worklog scellé (status=${status:-vide})"
    continue
  fi

  # Phase lue dans la fiche (source de vérité), repli index seulement si la clé est absente : l'éligibilité
  # et le snapshot reposent sur l'état réel, pas sur le cache (cf. core/feature-index-cache).
  st=0; feature_frontmatter_key_state "$repo_root/$feature_path" progress.phase || st=$?
  case "$st" in
    0) current_phase="$(feature_frontmatter_scalar "$repo_root/$feature_path" progress.phase)" ;;   # présente : fait foi, même vide
    1) : ;;                                                                                          # absente : phase de l'index
    *) current_phase="<indeterminable:$st>" ;;                                                       # illisible / dupliquée : jamais éligible
  esac
  current_status="$status"

  # Heuristique V1 : applique uniquement spec → implement
  [[ "$current_phase" != "spec" ]] && continue

  # Vérifie qu'au moins 1 fichier édité prouve un début d'implémentation
  # (filtre metadata/noise via is_structural_feature_edit, puis documentation
  # sous docs_root via is_implementation_edit, cf. workflow/
  # auto-progress-file-filter Phase 2 #4).
  scope="${key%%/*}"
  id="${key##*/}"
  fiche_path="$feature_path"
  worklog_path="$(dirname "$feature_path")/$id.worklog.md"

  has_real_edit=0
  while IFS= read -r edited_file; do
    [[ -z "$edited_file" ]] && continue

    # Revalidation Finding 1 Codex post-77d6d16 : la trace peut être stale
    # (index regénéré entre-temps, feature qui a perdu ce touches:). Avant
    # d'appliquer is_implementation_edit, on revérifie via l'index
    # courant que edited_file matche encore un touches: direct de $key.
    matches_direct=0
    while IFS=$'\t' read -r m_scope m_id _; do
      [[ -z "$m_scope" ]] && continue
      if [[ "$m_scope/$m_id" == "$key" ]]; then
        matches_direct=1
        break
      fi
    done < <(features_matching_path "$index_file" "$edited_file")

    if [[ "$matches_direct" -eq 0 ]]; then
      log_debug "auto-progress no-bump $key : trace stale ou touches: perdu pour $edited_file"
      continue
    fi

    if is_implementation_edit "$feature_path" "$edited_file" "$config_file"; then
      has_real_edit=$((has_real_edit + 1))
    fi
  done < <(jq -rs --arg k "$key" '[.[] | select(.feature == $k) | .file] | unique | .[]' "$trace_file" 2>/dev/null)

  if [[ "$has_real_edit" -eq 0 ]]; then
    log_debug "auto-progress no-bump $key : aucun édit structurel parmi les fichiers tracés"
    continue
  fi

  # Patch frontmatter : phase: spec → implement, updated: today
  feature_md="$repo_root/$feature_path"
  tmp=$(mktemp "${feature_md}.XXXXXX")
  # `spec` accepté nu, quoté ou suivi d'un commentaire inline : mêmes formes que
  # celles que normalise feature_frontmatter_scalar (sinon la fiche resterait en
  # `spec` alors que la garde a lu `spec`).
  spec_re='^  phase:[[:space:]]*["'"'"']?spec["'"'"']?[[:space:]]*(#.*)?$'
  awk -v today="$today" -v spec_re="$spec_re" '
    BEGIN{in_fm=0; in_prog=0; c=0}
    /^---$/{c++; print; if(c==1) in_fm=1; else {in_fm=0; in_prog=0}; next}
    in_fm && /^progress:/{in_prog=1; print; next}
    in_fm && in_prog && $0 ~ spec_re {print "  phase: implement"; next}
    in_fm && in_prog && /^  updated:/{print "  updated: " today; next}
    in_fm && in_prog && /^[^[:space:]]/{in_prog=0}
    {print}
  ' "$feature_md" > "$tmp"
  awk_rc=$?
  # Intégrité du temporaire AVANT toute inspection : awk doit avoir réussi et le
  # patch remplace des lignes une pour une, donc le nombre de lignes doit être
  # identique — sinon un fichier partiel pourrait remplacer la fiche (tronquée).
  if [[ "$awk_rc" -ne 0 ]] || [[ ! -s "$tmp" ]] \
     || [[ "$(wc -l < "$tmp" | tr -d ' ')" != "$(wc -l < "$feature_md" | tr -d ' ')" ]]; then
    rm -f "$tmp"
    log_debug "auto-progress no-bump $key : génération du temporaire invalide (awk rc=$awk_rc ou taille divergente)"
    continue
  fi
  # N'écrire historique et worklog qu'après un remplacement réel de `spec` : la
  # fiche est la source de vérité, un cache périmé ne fabrique pas de transition.
  # Preuve bornée au frontmatter et normalisée (le corps markdown peut contenir
  # « phase: implement » sans que la fiche ait changé).
  if [[ "$(feature_frontmatter_scalar "$tmp" progress.phase)" != "implement" ]]; then
    rm -f "$tmp"
    log_debug "auto-progress no-bump $key : phase réelle non remplacée (spec absente du frontmatter)"
    continue
  fi
  if [[ "$(cksum < "$feature_md" 2>/dev/null)" != "$feature_sig" ]]; then
    rm -f "$tmp"
    log_debug "auto-progress no-bump $key : fiche modifiée par un autre processus entre lecture et écriture"
    continue
  fi
  if ! mv "$tmp" "$feature_md" 2>/dev/null; then
    rm -f "$tmp"
    log_debug "auto-progress no-bump $key : écriture de la fiche impossible"
    continue
  fi

  # Snapshot de la transition (valeurs from = état réel lu dans la fiche avant patch), pour undo
  snapshot=$(jq -nc \
    --arg ts "$ts" \
    --arg feature "$key" \
    --arg path "$feature_path" \
    --arg from_phase "$current_phase" \
    --arg to_phase "implement" \
    --arg from_status "$current_status" \
    --arg to_status "$current_status" \
    '{ts: $ts, feature: $feature, path: $path, from: {phase: $from_phase, status: $from_status}, to: {phase: $to_phase, status: $to_status}}'
  )
  printf '%s\n' "$snapshot" >> "$history_file"

  # Trim history (FIFO). Profondeur configurable via
  # progress.history_max_entries dans .ai/config.yml (défaut 50).
  history_max="$(read_config 'progress.history_max_entries' '50' "$config_file")"
  if ! [[ "$history_max" =~ ^[0-9]+$ ]] || [[ "$history_max" -le 0 ]]; then
    history_max=50
  fi
  if [[ "$(wc -l < "$history_file")" -gt "$history_max" ]]; then
    tmp=$(mktemp "${history_file}.XXXXXX")
    tail -n "$history_max" "$history_file" > "$tmp" && mv "$tmp" "$history_file"
  fi


  # Append au worklog une ligne d'auto-progression (séparée des edits factuels).
  # Crée le worklog s'il n'existe pas (cas des agents non-Claude qui passent par
  # le pre-commit git sans avoir auto-worklog-flush pour créer le fichier).
  if [[ ! -f "$worklog_path" ]]; then
    printf '# Worklog — %s\n\n' "$key" > "$worklog_path"
  fi
  {
    printf '\n## %s — auto-progress\n' "$(date +"%Y-%m-%d %H:%M")"
    printf -- '- Bascule phase : spec → implement (édits réels détectés sur %s fichier(s))\n' "$has_real_edit"
    printf -- '- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)\n'
  } >> "$worklog_path"
done <<< "$features_touched"

# Rebuild index pour refléter les nouvelles phases
# Seulement si l'index est périmé (contrôle complet : dates, liste et empreinte
# du contenu des fiches) : un index frais serait reconstruit à l'identique, et
# sous Git Bash une reconstruction dépasse à elle seule le délai du hook Stop.
if ! feature_index_is_fresh "$repo_root/$AI_CONTEXT_FEATURES_DIR" "$index_file" \
  "$repo_root/.ai/.feature-index.checked" "$repo_root"; then
  bash "$script_dir/build-feature-index.sh" --write >/dev/null 2>&1 || true
fi

# Clear trace
: > "$trace_file"

exit 0
