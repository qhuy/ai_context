#!/bin/bash
# aic-release.sh — Checklist RELEASE.md automatisée (étapes mécaniques uniquement).
#
# Source-only : outillage mainteneur du repo ai_context lui-même (release DU
# template), pas rendu aux consommateurs — RELEASE.md et check-release-coherence.sh
# ne le sont pas non plus. Volontairement absent de la surface publique `aic.sh`.
#
# Automatise : tests (§1), rendus Copier critiques (§2), cohérence doc (§4, check
# automatique seulement). Reste volontairement manuel — jamais exécuté ici :
#   - §3 copier update sur un consommateur réel (besoin d'un repo externe) ;
#   - §5 choix SemVer (décision humaine) ;
#   - §6 commit + tag + push (irréversible, jamais automatisé) ;
#   - §7 sanity post-tag (le tag n'existe pas encore à ce stade).
# Informatif (jamais bloquant) : la commande d'état du parc (§8, rappelée en §7),
# à lancer APRÈS avoir poussé le tag — aic-fleet-status.sh --target vX.Y.Z, qui
# compare la version d'AI Context installée dans chaque projet à ce tag (AIC_FLEET_ROOT
# et AIC_FLEET_BRANCHES propagés s'ils sont définis). Rien n'est lancé ici : avant
# le tag, le parc serait comparé à la version précédente, donc trompeur.
#
# Usage : bash .ai/scripts/aic-release.sh [--skip-smoke] [--skip-renders] [--print-fleet-cmd]
#   --print-fleet-cmd : affiche seulement la commande d'état du parc (§8), puis sort.

set -uo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"
repo_root="$(vcs_root 2>/dev/null || pwd)"
cd "$repo_root"

skip_smoke=0
skip_renders=0

# Commande d'état du parc (§7 et §8) : version en préparation lue dans CHANGELOG.md
# (première section « ## [x.y.z] » hors Unreleased) UNIQUEMENT si son tag n'existe pas
# encore dans le dépôt. Juste après une publication, cette première section est la
# version déjà publiée : la prendre ferait déclarer le parc « à jour » à tort. Sinon
# (tag existant, dépôt illisible, CHANGELOG absent) : marqueur à remplacer. Le marqueur
# reste un mot simple : collé tel quel, `<vX.Y.Z>` serait lu comme une redirection par
# le shell ; `vX.Y.Z` laisse aic-fleet-status.sh refuser lui-même (code 2) : « tag
# introuvable » si un dossier de projets est connu, sinon « Aucun dossier de projets ».
release_version="$(sed -n 's/^## \[\([0-9][0-9.]*\)\].*/\1/p' "$repo_root/CHANGELOG.md" 2>/dev/null | sed -n '1p')"
release_tag="vX.Y.Z"
release_note="version à préciser : remplacer vX.Y.Z par la version publiée"
if [[ -n "$release_version" ]] \
  && [[ "$(git -C "$repo_root" rev-parse --is-inside-work-tree 2>/dev/null || true)" == "true" ]] \
  && ! git -C "$repo_root" rev-parse -q --verify "refs/tags/v$release_version" >/dev/null 2>&1; then
  release_tag="v$release_version"
  release_note="version issue de CHANGELOG.md (tag non encore créé), à vérifier"
fi
fleet_cmd=""
if [[ -n "${AIC_FLEET_ROOT:-}" ]]; then
  fleet_cmd="$fleet_cmd AIC_FLEET_ROOT=$(printf '%q' "$AIC_FLEET_ROOT")"
fi
if [[ -n "${AIC_FLEET_BRANCHES:-}" ]]; then
  fleet_cmd="$fleet_cmd AIC_FLEET_BRANCHES=$(printf '%q' "$AIC_FLEET_BRANCHES")"
fi
fleet_cmd="${fleet_cmd# }"
fleet_cmd="${fleet_cmd:+$fleet_cmd }bash .ai/scripts/aic-fleet-status.sh --target $release_tag"
for arg in "$@"; do
  case "$arg" in
    --print-fleet-cmd)
      # Affiche seulement la commande d'état du parc (§8) puis sort : sert au test.
      echo "$fleet_cmd"
      exit 0
      ;;
    --skip-smoke) skip_smoke=1 ;;
    --skip-renders) skip_renders=1 ;;
    -h|--help)
      echo "Usage: bash .ai/scripts/aic-release.sh [--skip-smoke] [--skip-renders] [--print-fleet-cmd]"
      exit 0
      ;;
    *)
      echo "Argument inconnu: $arg" >&2
      exit 2
      ;;
  esac
done

fail=0

# Temporaires : les X du gabarit mktemp terminent le nom. mktemp BSD (macOS) ne
# remplace que les X finaux : « aic-release-unit.XXXXXX.log » créait un fichier au
# nom littéral, et le passage suivant échouait sur « File exists ». Chaque
# temporaire est supprimé en sortie, interruption comprise, sauf un journal
# d'échec gardé exprès (keep_tmp) pour que son chemin affiché reste lisible.
tmp_base="${TMPDIR:-/tmp}"
tmp_base="${tmp_base%/}"
cleanup_paths=()
# shellcheck disable=SC2329  # appelée par le trap EXIT
cleanup_tmp() {
  if [[ ${#cleanup_paths[@]} -gt 0 ]]; then
    rm -rf "${cleanup_paths[@]}"
  fi
}
trap cleanup_tmp EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
# new_tmp <nom> [dir] : crée « aic-release-<nom>.XXXXXX » (dossier si « dir ») et
# l'inscrit au nettoyage ; chemin rendu dans $new_tmp_path.
new_tmp() {
  local mode=()
  [[ "${2:-}" == "dir" ]] && mode=(-d)
  if ! new_tmp_path="$(mktemp ${mode[@]+"${mode[@]}"} "$tmp_base/aic-release-$1.XXXXXX")"; then
    echo "❌ création du temporaire aic-release-$1 impossible sous $tmp_base — stop." >&2
    exit 1
  fi
  cleanup_paths+=("$new_tmp_path")
}
# keep_tmp <chemin> : retire ce temporaire du nettoyage de sortie.
keep_tmp() {
  local p kept=()
  for p in ${cleanup_paths[@]+"${cleanup_paths[@]}"}; do
    [[ "$p" == "$1" ]] || kept+=("$p")
  done
  cleanup_paths=(${kept[@]+"${kept[@]}"})
}

echo "═══ aic release — checklist RELEASE.md ═══"
echo

echo "── Pré-requis ──"
# `.git` est un fichier (pas un dossier) dans un worktree : interroger Git plutôt que tester `.git`.
if command -v git >/dev/null 2>&1 && [[ "$(git rev-parse --is-inside-work-tree 2>/dev/null || true)" == "true" ]]; then
  branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "?")"
  dirty_count="$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
  echo "  branche courante : $branch"
  if [[ "$dirty_count" -eq 0 ]]; then
    echo "  ✓ working tree propre"
  else
    echo "  ⚠️  working tree non propre ($dirty_count fichier(s)) — normal si tu es en train d'éditer §4/§5, sinon vérifier avant de tagger"
  fi
else
  echo "  ⚠️  pas de repo git détecté ; vérifie la propreté du working tree manuellement"
fi
echo

echo "── 1. Tests (RELEASE.md §1) ──"
# Suite unitaire complète : le smoke ne la rejoue plus.
new_tmp unit
unit_log="$new_tmp_path"
if bash "$repo_root/tests/run-unit-tests.sh" >"$unit_log" 2>&1; then
  echo "  ✓ tests unitaires PASS ($(tail -n 1 "$unit_log" | sed 's/^UNIT_TESTS: //'))"
  # Signaux d'une suite verte (test lent, objets Docker restants) : à voir avant de publier.
  { grep -E '^(SLOW |DOCKER_LEFTOVERS:)' "$unit_log" || true; } | sed 's/^/    ⚠️  /'
  rm -f "$unit_log"
else
  keep_tmp "$unit_log"
  echo "  ❌ tests unitaires FAIL — log complet : $unit_log"
  grep -E '^(FAIL|UNIT_TESTS:) ' "$unit_log"
  fail=1
fi
if [[ "$skip_smoke" -eq 1 ]]; then
  echo "  ⏭  ignoré (--skip-smoke)"
else
  new_tmp smoke
  smoke_log="$new_tmp_path"
  if bash "$repo_root/tests/smoke-test.sh" >"$smoke_log" 2>&1; then
    echo "  ✓ smoke-test PASS"
    rm -f "$smoke_log"
  else
    keep_tmp "$smoke_log"
    echo "  ❌ smoke-test FAIL — log complet : $smoke_log"
    tail -30 "$smoke_log"
    fail=1
  fi
fi
echo

echo "── 2. Rendus Copier critiques (RELEASE.md §2) ──"
if [[ "$skip_renders" -eq 1 ]]; then
  echo "  ⏭  ignoré (--skip-renders)"
elif ! command -v copier >/dev/null 2>&1; then
  echo "  ⚠️  copier introuvable ; étape ignorée"
else
  new_tmp renders dir
  render_root="$new_tmp_path"

  render_profile() {
    local name="$1"
    shift
    local extra_data=()
    local kv
    for kv in "$@"; do
      extra_data+=(--data "$kv")
    done
    local out_dir="$render_root/$name"
    local log_file="$render_root/$name.log"
    if ! copier copy --defaults --trust --vcs-ref=HEAD \
      --data project_name="smoke-$name" \
      ${extra_data[@]+"${extra_data[@]}"} \
      "$repo_root" "$out_dir" >"$log_file" 2>&1; then
      echo "  ❌ $name — rendu Copier échoué (log : $log_file)"
      tail -20 "$log_file"
      fail=1
      return
    fi
    if [[ ! -f "$out_dir/AGENTS.md" || ! -f "$out_dir/.ai/index.md" ]]; then
      echo "  ❌ $name — fichiers attendus absents (AGENTS.md / .ai/index.md)"
      fail=1
      return
    fi
    echo "  ✓ $name"
  }

  # Miroir exact des invocations documentées dans RELEASE.md §2 — garder les deux
  # listes synchronisées (le profil tfvc a été ajouté au gel v1.0).
  render_profile "standard"
  render_profile "lite" "adoption_mode=lite"
  render_profile "strict" "adoption_mode=strict"
  render_profile "docs" "docs_root=docs"
  render_profile "en" "commit_language=en"
  render_profile "codex" "agents=[codex]"
  render_profile "tfvc" "vcs_provider=tfvc"
  render_profile "fullstack" "scope_profile=fullstack" "tech_profile=fullstack-dotnet-react"

  rm -rf "$render_root"
fi
echo

echo "── 3. copier update sur un consommateur (RELEASE.md §3) ──"
echo "  ⏭  manuel — nécessite un repo consommateur réel, à tester sur une copie jetable :"
echo "     git clone --no-hardlinks <projet-consommateur> /tmp/update-test && cd /tmp/update-test"
echo "     copier update --vcs-ref=HEAD --conflict=rej --defaults --trust"
echo

echo "── 4. Documentation (RELEASE.md §4) ──"
new_tmp coherence
coherence_log="$new_tmp_path"
if bash "$script_dir/check-release-coherence.sh" >"$coherence_log" 2>&1; then
  echo "  ✓ check-release-coherence OK"
  rm -f "$coherence_log"
else
  echo "  ❌ check-release-coherence FAIL"
  cat "$coherence_log"
  rm -f "$coherence_log"
  fail=1
fi
echo "  ℹ️  Non automatisable — à vérifier humainement :"
echo "     - CHANGELOG.md : Unreleased finalisé sous le bon numéro de version"
echo "     - PROJECT_STATE.md : « Dernière version publiée » + roadmap à jour"
echo "     - MIGRATION.md : instructions si comportement utilisateur changé"
echo "     - .docs/features/**/*.md impactées : worklog à jour (fiche done : Historique)"
echo

cat <<'EOF'
── 5. Versioning (RELEASE.md §5) ──
  ℹ️  Décision humaine — SemVer (vMAJOR.MINOR.PATCH) :
     MAJOR : breaking pour `copier update`, ou retrait, renommage ou resserrement du contrat public
     MINOR : nouvelle option/script/hook additif
     PATCH : correction, doc-drift, sync template/runtime
     Règle qui fait foi : CONTRIBUTING.md § « Moratoire de surface (v1.0+) »

── 6. Commit + tag (RELEASE.md §6) ──
  ℹ️  Jamais exécuté par ce script (irréversible) — une fois la version décidée :
     git add CHANGELOG.md PROJECT_STATE.md ...
     git commit -m "chore(release): vX.Y.Z"
     git push origin main
     bash .ai/project/scripts/controles-github.sh   # contrôles GitHub verts sur ce commit
     git tag vX.Y.Z
     git push origin vX.Y.Z

── 7. Sanity post-release (RELEASE.md §7) ──
  ℹ️  À lancer une fois le tag poussé :
     copier copy --trust --vcs-ref=vX.Y.Z gh:qhuy/ai_context /tmp/ai-context-released
     bash /tmp/ai-context-released/.ai/scripts/check-shims.sh
     bash /tmp/ai-context-released/.ai/scripts/doctor.sh
EOF
echo "     $fleet_cmd   # état du parc (voir §8)"

echo
echo "── 8. État du parc (informatif, à lancer APRÈS avoir poussé le tag) ──"
# Informatif : aucune exécution ici et $fail n'est JAMAIS modifié. Avant le tag, le
# parc serait comparé à la version précédente (trompeur) ; --target vise la nouvelle.
echo "  ℹ️  Une fois le tag poussé ($release_note) :"
echo "     $fleet_cmd"

echo
if [[ "$fail" -eq 0 ]]; then
  echo "✅ Étapes automatisables PASS — §3/§5/§6/§7 restent manuels (voir ci-dessus)."
else
  echo "❌ Au moins une étape automatisable a échoué — stop, ne pas tagger avant remédiation."
fi
exit "$fail"
