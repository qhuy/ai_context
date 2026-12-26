#!/bin/bash
# check-dogfood-drift.sh — Compare le runtime source avec le rendu dogfood.
#
# Usage:
#   bash .ai/scripts/check-dogfood-drift.sh
#
# AIC_DOGFOOD_RENDERS=<dossier> : garde les rendus Copier dans ce dossier au premier
# appel et les relit ensuite. Réservé à un test qui compare plusieurs fois le même
# modèle : le modèle ne doit pas changer entre deux appels.

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
source "$script_dir/dogfood-runtime-lib.sh"
cd "$repo_root"

if [[ ! -f "copier.yml" || ! -d "template" ]]; then
  echo "❌ check-dogfood-drift doit être lancé depuis le repo source ai_context" >&2
  exit 1
fi
if ! command -v copier >/dev/null 2>&1; then
  echo "❌ copier introuvable" >&2
  exit 1
fi

src_copy="$(mktemp -d /tmp/ai-context-dogfood-src-XXXXXX)"
out_root="$(mktemp -d /tmp/ai-context-dogfood-drift-XXXXXX)"
trap 'rm -rf "$src_copy" "$out_root"' EXIT

render_root="${AIC_DOGFOOD_RENDERS:-$out_root}"
reuse_renders=0
if [[ -f "$render_root/.complet" ]]; then
  reuse_renders=1
  echo "rendus relus sans être refaits : $render_root" >&2
else
  mkdir -p "$render_root"
  rsync -a --delete "${DOGFOOD_SOURCE_COPY_RSYNC_EXCLUDES[@]}" "$repo_root/" "$src_copy/"
fi

diff_found=0

render_profile() {
  local profile="$1"
  local out_dir="$2"
  local scope_profile="$3"
  local adoption_mode="$4"
  local tech_profile="$5"
  local agents_json="$6"
  local enable_ci_guard="$7"
  local copy_log="$out_root/$profile.copy.log"
  shift 7
  local extra_data=()
  local kv
  for kv in "$@"; do
    extra_data+=(--data "$kv")
  done

  if [[ "$reuse_renders" -eq 1 ]]; then
    [[ -d "$out_dir/.ai" ]] || { echo "❌ rendu à relire absent ($profile)" >&2; exit 1; }
    echo "profile-render: $profile"
    return 0
  fi
  if ! copier copy --defaults --trust \
    --data project_name=ai_context \
    --data project_description='Template copier pour industrialiser le contexte des agents IA' \
    --data scope_profile="$scope_profile" \
    --data adoption_mode="$adoption_mode" \
    --data tech_profile="$tech_profile" \
    --data commit_language=fr \
    --data docs_root=.docs \
    --data agents="$agents_json" \
    --data enable_ci_guard="$enable_ci_guard" \
    --data modules='[regles, contrats, procedures, relectures, inter-depots, lots]' \
    ${extra_data[@]+"${extra_data[@]}"} \
    "$src_copy" "$out_dir" >"$copy_log" 2>&1; then
    echo "❌ rendu Copier échoué ($profile)" >&2
    sed -n '1,160p' "$copy_log" >&2
    exit 1
  fi
  echo "profile-render: $profile"
}

expect_profile_file() {
  local profile="$1"
  local out_dir="$2"
  local rel="$3"
  if [[ ! -f "$out_dir/$rel" ]]; then
    echo "profile-drift: $profile missing $rel"
    diff_found=1
  fi
}

check_profile_sanity() {
  local profile="$1"
  local out_dir="$2"
  shift 2
  local rel

  for rel in "$@"; do
    expect_profile_file "$profile" "$out_dir" "$rel"
  done

  if ! (cd "$out_dir" && bash .ai/scripts/check-shims.sh >/dev/null 2>&1); then
    echo "profile-drift: $profile check-shims failed"
    diff_found=1
  fi
}

# Sanity de contenu sur les fichiers scopés (règles back/front/tech, .cursor,
# copilot-instructions.md, .cursor/rules/*.mdc, .codex/hooks.json...) qui n'existent que
# dans les profils conditionnels et n'ont donc PAS de copie runtime dogfoodée
# dans ce repo (scope_profile=minimal) contre laquelle comparer le contenu
# octet-à-octet. Seul filet possible ici : ni vide, ni Jinja non résolu — ça
# attrape une vraie régression de rendu (variable mal nommée, conditionnelle
# cassée) que la seule vérification d'existence laisserait passer.
check_rendered_file_sanity() {
  local profile="$1"
  local out_dir="$2"
  local rel="$3"
  local path="$out_dir/$rel"
  [[ -f "$path" ]] || return 0
  if [[ ! -s "$path" ]]; then
    echo "profile-drift: $profile/$rel rendu vide"
    diff_found=1
  elif grep -qE '\{\{|\{%' "$path"; then
    echo "profile-drift: $profile/$rel contient du Jinja non résolu"
    diff_found=1
  fi
}

compare_file() {
  local label="$1"
  local src="$2"
  local dst="$3"
  if [[ ! -e "$dst" ]]; then
    echo "missing-runtime: $label ($dst)"
    diff_found=1
  # Comparaison insensible aux fins de ligne : sous Windows, core.autocrlf=true
  # rend le working tree en CRLF alors que Copier/Jinja rend en LF. Ce n'est pas
  # un drift de contenu ; sans cette normalisation, tout fichier remonte en drift.
  elif ! cmp -s "$src" "$dst" && ! cmp -s <(tr -d '\r' < "$src") <(tr -d '\r' < "$dst"); then
    echo "drift: $label"
    diff_found=1
  fi
}

compare_tree() {
  local label="$1"
  local src="$2"
  local dst="$3"
  local rel
  local -a rels=()
  if [[ ! -d "$dst" ]]; then
    echo "missing-runtime: $label ($dst)"
    diff_found=1
    return
  fi
  # Lire d'abord, écrire ensuite : avec Bash 3.2, une boucle qui écrit dans un tube
  # pendant que son propre processus enfant se termine perd son écriture
  # (« Interrupted system call ») ; une ligne d'écart manquait alors que
  # `diff_found` restait posé.
  while IFS= read -r rel; do
    rels+=("$rel")
  done < <(cd "$src" && find . -type f | sed 's#^\./##' | sort)
  for rel in ${rels[@]+"${rels[@]}"}; do
    dogfood_is_runtime_extra_ignored "$label" "$rel" && continue
    compare_file "$label/$rel" "$src/$rel" "$dst/$rel"
  done

  rels=()
  while IFS= read -r rel; do
    rels+=("$rel")
  done < <(cd "$dst" && find . -type f | sed 's#^\./##' | sort)
  for rel in ${rels[@]+"${rels[@]}"}; do
    dogfood_is_runtime_extra_ignored "$label" "$rel" && continue
    if [[ ! -e "$src/$rel" ]]; then
      echo "extra-runtime: $label/$rel"
      diff_found=1
    fi
  done
}

echo "═══ check-dogfood-drift ═══"

out="$render_root/dogfood-minimal"
out_conditional="$render_root/fullstack-cursor"
out_codex_hooks="$render_root/codex-hooks"
out_go_expo="$render_root/go-expo"
out_python_react="$render_root/python-react"
out_go_flutter="$render_root/go-flutter"

# Rendus indépendants : lancés ensemble, puis attendus un par un.
render_pids=()
render_profile "dogfood-minimal" "$out" "minimal" "standard" "generic" '["claude","codex"]' "true" &
render_pids+=("$!")
render_profile "fullstack-cursor" "$out_conditional" "fullstack" "strict" "fullstack-dotnet-react" '["claude","codex","cursor","copilot"]' "false" "enable_copilot_shim=true" &
render_pids+=("$!")
render_profile "codex-hooks" "$out_codex_hooks" "minimal" "standard" "generic" '["claude","codex"]' "true" "enable_codex_hooks=true" &
render_pids+=("$!")
render_profile "go-expo" "$out_go_expo" "fullstack" "standard" "generic" '["claude","codex","cursor"]' "true" "back_tech=go" "front_tech=expo" &
render_pids+=("$!")
render_profile "python-react" "$out_python_react" "fullstack" "standard" "generic" '["claude","codex"]' "true" "back_tech=python" "front_tech=react" &
render_pids+=("$!")
render_profile "go-flutter" "$out_go_flutter" "fullstack" "standard" "generic" '["claude","codex","cursor"]' "true" "back_tech=go" "front_tech=flutter" &
render_pids+=("$!")
render_failed=0
for render_pid in "${render_pids[@]}"; do
  wait "$render_pid" || render_failed=1
done
[[ "$render_failed" -eq 0 ]] || exit 1
: > "$render_root/.complet"

check_profile_sanity "fullstack-cursor" "$out_conditional" \
  ".cursor/rules/back.mdc" \
  ".cursor/rules/front.mdc" \
  ".github/copilot-instructions.md" \
  ".ai/rules/tech-dotnet.md" \
  ".ai/rules/tech-react.md" \
  ".ai/rules/stack-fullstack-dotnet-react.md"
check_profile_sanity "codex-hooks" "$out_codex_hooks" \
  ".codex/hooks.json"
# Presets par scope (core/tech-stack-presets) : le profil fullstack-cursor garde
# l'ancien tech_profile (compatibilité) ; go-expo passe par back_tech/front_tech.
check_profile_sanity "go-expo" "$out_go_expo" \
  ".ai/rules/tech-go.md" \
  ".ai/rules/tech-expo.md" \
  ".ai/rules/stack-auth.md" \
  ".cursor/rules/front.mdc"
for rel in ".ai/rules/tech-go.md" ".ai/rules/tech-expo.md" ".ai/rules/stack-auth.md" ".cursor/rules/front.mdc"; do
  check_rendered_file_sanity "go-expo" "$out_go_expo" "$rel"
done
check_profile_sanity "fullstack-cursor" "$out_conditional" ".ai/rules/stack-auth.md"
check_rendered_file_sanity "fullstack-cursor" "$out_conditional" ".ai/rules/stack-auth.md"
# Python (core/tech-python-preset) : même contrôle de rendu, côté back, avec un front React.
check_profile_sanity "python-react" "$out_python_react" \
  ".ai/rules/tech-python.md" \
  ".ai/rules/tech-react.md" \
  ".ai/rules/stack-auth.md"
for rel in ".ai/rules/tech-python.md" ".ai/rules/tech-react.md" ".ai/rules/stack-auth.md"; do
  check_rendered_file_sanity "python-react" "$out_python_react" "$rel"
done
# Flutter (core/tech-flutter-preset) : même contrôle de rendu, côté front, avec un back Go.
check_profile_sanity "go-flutter" "$out_go_flutter" \
  ".ai/rules/tech-go.md" \
  ".ai/rules/tech-flutter.md" \
  ".ai/rules/stack-auth.md" \
  ".cursor/rules/front.mdc"
for rel in ".ai/rules/tech-go.md" ".ai/rules/tech-flutter.md" ".ai/rules/stack-auth.md" ".cursor/rules/front.mdc"; do
  check_rendered_file_sanity "go-flutter" "$out_go_flutter" "$rel"
done

# Sanity de contenu sur les fichiers scopés sans copie runtime (pilotage P7) :
# back/front/architecture/security/handoff n'existent pas non plus dans le
# profil minimal dogfoodé (scope_profile=minimal) mais sont bien rendus par
# fullstack-cursor (scope_profile=fullstack) — seule occasion de les vérifier.
for rel in \
  ".ai/rules/back.md" ".ai/rules/front.md" ".ai/rules/architecture.md" \
  ".ai/rules/security.md" ".ai/rules/handoff.md" \
  ".ai/rules/tech-dotnet.md" ".ai/rules/tech-react.md" \
  ".ai/rules/stack-fullstack-dotnet-react.md" \
  ".cursor/rules/back.mdc" ".cursor/rules/front.mdc" \
  ".github/copilot-instructions.md"; do
  check_rendered_file_sanity "fullstack-cursor" "$out_conditional" "$rel"
done
check_rendered_file_sanity "codex-hooks" "$out_codex_hooks" ".codex/hooks.json"

compare_tree ".ai" "$out/.ai" ".ai"
compare_file ".claude/settings.json" "$out/.claude/settings.json" ".claude/settings.json"
compare_tree ".claude/output-styles" "$out/.claude/output-styles" ".claude/output-styles"
# .codex/ est dogfoodé depuis le 2026-08-08 : le profil minimal le rend par
# défaut (enable_codex_hooks=true) et le repo source consomme donc ses propres
# hooks Codex. Sans cette comparaison, l'absence du fichier runtime passait
# inaperçue (le sanity check du profil conditionnel ne regarde que le rendu).
compare_tree ".codex" "$out/.codex" ".codex"
compare_tree ".claude/skills" "$out/.claude/skills" ".claude/skills"
compare_tree ".agents" "$out/.agents" ".agents"
compare_tree ".githooks" "$out/.githooks" ".githooks"
compare_file "AGENTS.md" "$out/AGENTS.md" "AGENTS.md"
compare_file "CLAUDE.md" "$out/CLAUDE.md" "CLAUDE.md"
compare_file "README_AI_CONTEXT.md" "$out/README_AI_CONTEXT.md" "README_AI_CONTEXT.md"
compare_file ".docs/FEATURE_TEMPLATE.md" "$out/.docs/FEATURE_TEMPLATE.md" ".docs/FEATURE_TEMPLATE.md"
compare_tree ".docs/frames" "$out/.docs/frames" ".docs/frames"
compare_tree ".docs/pilots" "$out/.docs/pilots" ".docs/pilots"

echo
dogfood_print_source_only_ignored

if [[ "$diff_found" -eq 0 ]]; then
  echo
  echo "✅ Runtime dogfood aligné avec le rendu Copier minimal ; profils conditionnels fullstack-cursor et codex-hooks rendus."
else
  echo
  echo "❌ Drift détecté. Relance : bash .ai/scripts/dogfood-update.sh --apply"
fi

exit "$diff_found"
