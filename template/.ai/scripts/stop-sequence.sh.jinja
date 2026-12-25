#!/bin/bash
# stop-sequence.sh — Hook Stop UNIQUE (fin de tour Claude).
#
# Les hooks Stop de Claude Code tournent EN PARALLELE (ordre non garanti, cf.
# doc officielle "All matching hooks run in parallel"). Or le gate doc
# (stop-doc-gate.sh) doit observer le working tree AVANT que auto-worklog-flush.sh
# ne touche les worklogs/fiches : sinon l'entree worklog auto-appendee satisferait
# le gate (proxie "fiche OU worklog touche") et neutraliserait le blocage.
#
# On serialise donc tout dans un seul hook Stop :
#   1. stop-doc-gate.sh (read-only) D'ABORD. S'il renvoie decision:block, on relaie
#      le motif et on N'ARCHIVE PAS ce tour (le worklog reste honnete ; l'archivage
#      se fera au vrai Stop suivant, .session-edits.log n'etant pas consomme).
#   2. Sinon : auto-worklog-flush.sh -> auto-progress.sh -> context-relevance-log.sh
#      summary (sequentiel, ordre preserve), puis on relaie l'eventuel
#      additionalContext (warn orphelins) emis par le gate.
#
# Best-effort : aucune erreur d'archivage ne bloque la fin de tour. Le gate reste
# la seule source de blocage ; l'archivage est non bloquant.
#
# Visibilite : les fichiers de fiches ecrits par l'archivage (journaux, phases),
# reperes par comparaison d'empreintes avant/apres, sont listes dans un systemMessage, pour que le developpeur sache ce qui a ete
# ecrit sans le lui avoir demande. Rien n'est affiche s'il n'y a pas d'ecriture.

set -uo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"

# Payload Stop (stdin JSON) lu une seule fois, relaye au gate (stop_hook_active).
stdin_json=""
if [[ ! -t 0 ]]; then
  stdin_json="$(cat 2>/dev/null || true)"
fi

# ─── 1. Gate read-only (stderr du gate relaye tel quel) ───
gate_out="$(printf '%s' "$stdin_json" | bash "$script_dir/stop-doc-gate.sh" || true)"

if printf '%s' "$gate_out" | grep '"decision":"block"' >/dev/null; then
  printf '%s\n' "$gate_out"
  exit 0
fi

# ─── 2. Pas de blocage : archivage best-effort, sequentiel ───
repo_root="$(cd "$script_dir/../.." && pwd)"
# Dossier des fiches : source canonique `_lib.sh` (docs_root rendu par Copier).
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh" 2>/dev/null || AI_CONTEXT_FEATURES_DIR=".docs/features"
features_root="$AI_CONTEXT_FEATURES_DIR"
[[ "$features_root" == /* ]] || features_root="$repo_root/$features_root"

# Empreinte (CRC, taille, chemin) de chaque fichier du dossier des fiches :
# la comparaison avant/après ne dépend ni de l'horloge ni de la précision des
# dates du système de fichiers, et couvre les remplacements par fichier
# temporaire puis `mv`.
features_snapshot() {
  [[ -d "$features_root" ]] || return 0
  find "$features_root" -type f -exec cksum {} + 2>/dev/null | LC_ALL=C sort
}
snapshot_before="$(features_snapshot)"

bash "$script_dir/auto-worklog-flush.sh" >/dev/null 2>&1 || true
bash "$script_dir/auto-progress.sh" >/dev/null 2>&1 || true
bash "$script_dir/context-relevance-log.sh" summary >/dev/null 2>&1 || true

# Fichiers apparus ou modifiés pendant l'archivage : lignes d'empreinte
# absentes de l'état initial. Préfixe retiré par expansion shell : le chemin du
# dépôt n'est jamais interprété comme une expression régulière.
snapshot_after="$(features_snapshot)"
auto_written="$(LC_ALL=C comm -13 <(printf '%s\n' "$snapshot_before") <(printf '%s\n' "$snapshot_after") \
  | while read -r _crc _size written_path; do
      [[ -n "$written_path" ]] && printf '%s\n' "${written_path#"$repo_root/"}"
    done | LC_ALL=C sort -u | sed -n '1,20p')"

system_msg=""
if [[ -n "$auto_written" ]]; then
  # Différence globale du dossier des fiches pendant l'archivage : attribution
  # probable, pas certaine (une écriture concurrente dans cet intervalle serait
  # aussi listée).
  system_msg="Fichiers de fiches modifiés pendant l'archivage de fin de tour (journaux, phases) : $(printf '%s' "$auto_written" | paste -sd ',' - | sed 's/,/, /g')"
fi

# Relaie l'eventuel warn (additionalContext orphelins) du gate, avec la liste
# des ecritures automatiques quand il y en a.
if [[ -n "$system_msg" ]] && command -v jq >/dev/null 2>&1; then
  if [[ -n "$gate_out" ]] && printf '%s' "$gate_out" | jq -e . >/dev/null 2>&1; then
    printf '%s' "$gate_out" | jq -c --arg m "$system_msg" '.systemMessage = ([.systemMessage // empty, $m] | join("\n"))'
  else
    [[ -n "$gate_out" ]] && printf '%s\n' "$gate_out" >&2
    jq -nc --arg m "$system_msg" '{systemMessage: $m}'
  fi
elif [[ -n "$system_msg" ]]; then
  # Sans jq : message JSON construit à la main (antislash et guillemet
  # échappés, caractères de contrôle retirés) ; un avertissement du gate,
  # qui exige déjà jq pour être produit, est alors relayé sur la sortie d'erreur.
  escaped_msg="$(printf '%s' "$system_msg" | LC_ALL=C tr -d '\000-\037' | sed 's/\\/\\\\/g; s/"/\\"/g')"
  [[ -n "$gate_out" ]] && printf '%s\n' "$gate_out" >&2
  printf '{"systemMessage":"%s"}\n' "$escaped_msg"
else
  [[ -n "$gate_out" ]] && printf '%s\n' "$gate_out"
fi

exit 0
