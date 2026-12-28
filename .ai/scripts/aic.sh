#!/bin/bash
# aic.sh — surface canonique aic pour agents hookés et non-hookés.
#
# But : exposer une taxonomie scriptable alignée avec les skills publics :
# frame / status / diagnose / document-feature / review / ship.
# Le pilotage transverse reste skill-only (`aic-pilot`) car il repose sur
# challenge humain et questions une par une.
# Les commandes techniques restent disponibles pour maintenance, sans remplacer
# la surface utilisateur aic-*.
#
# Usage :
#   bash .ai/scripts/aic.sh <command> [args...]
#   bash .ai/scripts/aic.sh --help
#
# Exit codes : ceux du script ciblé.

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_vcs.sh
. "$script_dir/_vcs.sh"
repo_root="$(vcs_root)"
_aic_tmp_files=()

_aic_cleanup_tmp_files() {
  local tmp
  for tmp in "${_aic_tmp_files[@]:-}"; do
    [[ -n "$tmp" ]] && rm -f "$tmp" 2>/dev/null || true
  done
}

trap _aic_cleanup_tmp_files EXIT

# _aic_mktemp_file <variable> <nom> : crée « ai-context-<nom>.XXXXXX » sous TMPDIR,
# l'inscrit au nettoyage de sortie et range son chemin dans <variable>.
# Les X terminent le nom : mktemp BSD (macOS) ne remplace que les X finaux, un
# suffixe après eux donnait un nom littéral qui faisait échouer le passage suivant
# sur « File exists ». À appeler hors de $(…) : dans un sous-shell, l'inscription
# au tableau de nettoyage serait perdue.
_aic_mktemp_file() {
  local _aic_new_tmp
  _aic_new_tmp="$(mktemp "${TMPDIR:-/tmp}/ai-context-$2.XXXXXX")" || return 1
  _aic_tmp_files+=("$_aic_new_tmp")
  printf -v "$1" '%s' "$_aic_new_tmp"
}

print_help() {
  cat <<'HELP'
Usage: bash .ai/scripts/aic.sh <command> [args...]

CLI aic — surface scriptable alignée avec les skills aic-*.

Surface classifiée (contrat public v1.0) — 4 niveaux :
  stable              gelée : retrait ou renommage = MAJOR
  stable-maintenance  publique et documentée : nom, rôle et code de retour gelés ;
                      la forme exacte de la sortie texte ne l'est pas
  deprecated          fonctionne encore, retrait en version majeure ultérieure, ne plus utiliser
  interne             non contractuelle (plomberie hooks), peut changer en MINOR

── stable ──
  init         parcours guidé post-scaffold : doctor, hooks git, prochaine étape
  onboard      skill-only : utiliser aic-onboard pour peupler/migrer l'overlay projet .ai/project
  frame "<objectif>"
               bootstrap de contexte : scope probable, docs à lire, feature candidates
               Ne remplace pas le skill aic-frame pour un cadrage critique.
  pilot        skill-only : utiliser aic-pilot pour audit général ou suivi transverse
  dev-plan     skill-only : utiliser aic-dev-plan pour structurer l'exécution multi-étapes
  dev          préconditions et configuration d'aic-dev (développement autonome jusqu'à la PR) ;
               ne lance rien : le run part du skill aic-dev après un go sur « Exécution : aic-dev »
               'dev launch <nom-court> <scope/id>...' : vérifie les conditions d'un chantier autonome
               (AI_CONTEXT_DEV_UNATTENDED=1) et l'annonce, sans rien créer ; codes 0, 2, 3, 4
               'dev plan <nom-court> <plan.md>' : lance, valide le plan puis crée le dossier du
               chantier, sa branche de suivi et sa PR en brouillon ; aussi 'dev check-plan',
               'dev elements', 'dev check-lot', 'dev scopes' (dev-batch.sh) ; code 5 = blocage
               'dev round <fichier-de-lot> --verdict=<v> --review=<type>,<empreinte>,<b>,<M>,<m>...|--blocked=<raison>' :
               boucle de correction sans plafond, livraison par gravité ; sortie deliver,
               continue, blocked ou not-converged
               'dev base|complement|relaunch <fichier-de-lot>' : branche de départ d'un lot, lot
               complémentaire, relance d'un lot bloqué ou en attente ; lecture seule
               'dev report|finish <dossier-du-chantier>' : compte rendu de chantier ; finish le
               dépose sur la branche de suivi et sort la PR de suivi du brouillon
  status       état actionnable : features, delta, hooks, checks, prochaine action
  diagnose ["symptôme"]
               diagnostic court du goulot probable et prochaine action
  document-feature [path]
               sans path : docs/features à vérifier depuis le delta courant ;
               avec path : contexte feature juste-à-temps pour ce fichier
  review       synthèse review-friendly du delta courant
  ship         rapport de sortie : delta, tableau des contrôles structurels de livraison,
               preuve de revue, commit proposé ; code 1 si un contrôle bloquant échoue (❌)

── stable-maintenance ──
  doctor       diagnostic non destructif (dépendances, hooks, index, checks)
  migrate      migration frontmatter ; sous-commandes explicites :
               'migrate plan' inventorie sans écrire ; 'migrate all [--apply]' orchestre les migrations
               'migrate okf-type' backfille type ; 'migrate okf-indexes' génère les index Markdown
               'migrate reference-accuracy' pose accuracy sur les références de règle métier (jamais aligned)
  repair [--apply]
               plan de réparation du mesh ; --apply reconstruit seulement l'index
  modules [--prune [--apply]]
               modules installés ; --prune liste puis, avec --apply, supprime les fichiers
               restés d'un module absent (utile sous TFVC)
  repair-copier-metadata [--apply] [--src-path <src>] [--commit <ref>]
               recrée .copier-answers.yml si absent ou incomplet
  template-diff [--src-path <src>] [--vcs-ref <ref>]
               rend le template dans /tmp et liste les écarts sans toucher au repo
  resume       buckets EN COURS / BLOQUÉES / STALE / À FAIRE
  audit        audit-features.sh (discover <scope>)
  check        check-features.sh (frontmatter + scope + depends_on + touches)
  check-docs   check-feature-docs.sh (sections feature ; --strict <scope/id> avant DONE)
  coverage     check-feature-coverage.sh (orphelins)
  shims        check-shims.sh (cohérence shims racine ↔ .ai/index.md)
  index        build-feature-index.sh (rebuild .ai/.feature-index.json)
  pr-report    rapport markdown/json d'impact feature depuis un diff git
  essai [arguments] | --non "<raison>"
               essaie le changement avec quality.try_cmd et en garde la trace
  measure      taille contexte injecté par les hooks
  product-status
               vue des initiatives product et features dev liées
  product-portfolio
               comparaison read-only : impact, confiance, coût, recommandation
  product-review product/<id>
               review décisionnelle d'une initiative product
  knowledge <impacts|check-links|copies|fingerprint|repos|link|search|publish|import|freshness>
               règles métier et fiches : livrables touchés, liens, copies, empreinte, dépôts ;
               search, publish, import et freshness ne servent que l'ancien hub, sans évolution

── deprecated ──
  frame-bootstrap "<objectif>"
               alias historique de frame — préférer 'frame'
  frame-context "<objectif>"
               alias historique de frame — préférer 'frame'

── interne ──
  search "<mots>"
               route expérimentale vers features-search.sh ; non contractuelle
               tant que le rappel sur corpus consommateur n'est pas mesuré
  reminder     pre-turn-reminder.sh (sortie text ou json) — invoqué par les hooks
  usage-claude --lot <session.jsonl>|--project <slug> [--prices FILE]
               mesure tokens par lot depuis les transcripts Claude Code ; non
               contractuelle, dépend du format de transcript externe
  usage-codex --rollout <fichier.jsonl>... [--group-by-source] [--prices FILE]
               mesure tokens par lot depuis les rollouts Codex ; non
               contractuelle, dépend du format de rollout externe

Help : --help, -h, help
HELP
}

status_label() {
  if "$@" >/dev/null 2>&1; then
    printf 'OK'
  else
    printf 'ATTENTION'
  fi
}

# build_feature_index_tmp <variable> : construit l'index des fiches dans un
# temporaire inscrit au nettoyage et range son chemin dans <variable>.
build_feature_index_tmp() {
  local _aic_index_tmp
  _aic_mktemp_file _aic_index_tmp feature-index || return 1
  if bash "$script_dir/build-feature-index.sh" >"$_aic_index_tmp" 2>/dev/null; then
    printf -v "$1" '%s' "$_aic_index_tmp"
    return 0
  fi
  rm -f "$_aic_index_tmp"
  return 1
}

yaml_scalar() {
  local file="$1"
  local key="$2"
  [[ -f "$file" ]] || return 1
  awk -F': *' -v key="$key" '$1 == key { print $2; found=1; exit } END { exit found ? 0 : 1 }' "$file" \
    | sed 's/^["'\'']//' | sed 's/["'\'']$//'
}

infer_project_name() {
  yaml_scalar "$repo_root/.ai/config.yml" project_id 2>/dev/null \
    || yaml_scalar "$repo_root/.copier-answers.yml" project_name 2>/dev/null \
    || basename "$repo_root"
}

infer_docs_root() {
  yaml_scalar "$repo_root/.ai/config.yml" docs_root 2>/dev/null \
    || yaml_scalar "$repo_root/.copier-answers.yml" docs_root 2>/dev/null \
    || echo ".docs"
}

infer_scope_profile() {
  local docs_root has_back has_front has_arch has_security
  docs_root="$(infer_docs_root)"
  has_back=0
  has_front=0
  has_arch=0
  has_security=0
  [[ -d "$repo_root/$docs_root/features/back" ]] && has_back=1
  [[ -d "$repo_root/$docs_root/features/front" ]] && has_front=1
  [[ -d "$repo_root/$docs_root/features/architecture" ]] && has_arch=1
  [[ -d "$repo_root/$docs_root/features/security" ]] && has_security=1
  if [[ "$has_back$has_front" == "11" ]]; then
    echo "fullstack"
  elif [[ "$has_back$has_arch$has_security" == "111" ]]; then
    echo "backend"
  else
    echo "minimal"
  fi
}

infer_agents_yaml() {
  local found=0
  [[ -f "$repo_root/.claude/settings.json" || -f "$repo_root/CLAUDE.md" ]] && { echo "  - claude"; found=1; }
  [[ -f "$repo_root/AGENTS.md" ]] && { echo "  - codex"; found=1; }
  [[ -d "$repo_root/.cursor" ]] && { echo "  - cursor"; found=1; }
  # `gemini` n'est plus inféré depuis un GEMINI.md résiduel : l'agent est déprécié
  # en v1.0 (aucun artefact rendu), donc reconstruire une réponse qui le
  # sélectionne n'a plus de sens pour un projet réparé.
  [[ -f "$repo_root/.github/copilot-instructions.md" ]] && { echo "  - copilot"; found=1; }
  [[ "$found" -eq 0 ]] && printf '%s\n%s\n' "  - claude" "  - codex"
}

infer_adoption_mode() {
  if [[ ! -d "$repo_root/.githooks" ]]; then
    echo "lite"
  elif [[ -f "$repo_root/.github/workflows/ai-context-check.yml" ]]; then
    echo "standard"
  else
    echo "standard"
  fi
}

# infer_modules — liste YAML des modules installés d'après `.ai/modules.tsv`. Sans ce
# fichier, le projet date d'avant les modules et les porte tous.
infer_modules() {
  local manifest="$repo_root/.ai/modules.tsv"
  if [[ -r "$manifest" ]]; then
    awk -F'\t' '$1 == "module" && $3 == "installe" { list = list (list == "" ? "" : ", ") $2 } END { print "[" list "]" }' "$manifest"
  else
    echo "[regles, contrats, procedures, relectures, inter-depots, lots]"
  fi
}

# require_module <nom> — arrête la commande quand son module n'est pas installé.
require_module() {
  module_installed "$1" "$repo_root" && return 0
  echo "Commande indisponible : le module « $1 » n'est pas installé. L'ajouter : docs/upgrading.md du dépôt ai_context, « Choisir ses modules » ; état : bash .ai/scripts/aic.sh modules" >&2
  exit 2
}

write_repaired_answers() {
  local target="$1"
  local src_path="$2"
  local commit_ref="$3"
  local project_name docs_root scope_profile adoption_mode vcs_provider_value
  project_name="$(infer_project_name)"
  docs_root="$(infer_docs_root)"
  scope_profile="$(infer_scope_profile)"
  adoption_mode="$(infer_adoption_mode)"
  vcs_provider_value="$(vcs_provider)"
  cat >"$target" <<EOF
# Changes here will be overwritten by Copier
_src_path: $src_path
_commit: $commit_ref
project_name: $project_name
project_description: ""
scope_profile: $scope_profile
adoption_mode: $adoption_mode
vcs_provider: $vcs_provider_value
tech_profile: generic
commit_language: fr
docs_root: $docs_root
agents:
$(infer_agents_yaml)
enable_ci_guard: true
modules: $(infer_modules)
EOF
}

inside_git_repo() {
  [[ "$(vcs_provider)" == "git" ]] && git rev-parse --is-inside-work-tree >/dev/null 2>&1
}

staged_count() {
  vcs_staged_paths | wc -l | tr -d ' '
}

modified_count() {
  vcs_pending_paths | wc -l | tr -d ' '
}

changed_files_for_report() {
  if [[ "$(staged_count)" -gt 0 ]]; then
    vcs_staged_paths
  else
    vcs_pending_paths
  fi
}

review_args_for_current_delta() {
  if [[ "$(staged_count)" -gt 0 ]]; then
    printf '%s\n' "--staged"
  fi
}

infer_scope_from_text() {
  local text
  text="$(printf '%s' "$*" | LC_ALL=C tr '[:upper:]' '[:lower:]')"
  case "$text" in
    *product*|*produit*|*roadmap*|*portfolio*|*initiative*|*priorit*) echo "product" ;;
    *core*|*noyau*|*runtime*|*template*|*copier*|*scaffold*|*aic*) echo "core" ;;
    *front*|*ui*|*ux*|*react*|*vue*|*css*|*page*|*écran*|*ecran*) echo "front" ;;
    *back*|*api*|*server*|*serveur*|*database*|*db*|*sql*|*endpoint*) echo "back" ;;
    *archi*|*architecture*|*design*) echo "architecture" ;;
    *security*|*sécurité*|*securite*|*auth*|*permission*|*droit*) echo "security" ;;
    *test*|*qualit*|*qa*|*ci*|*smoke*) echo "quality" ;;
    *workflow*|*agent*|*skill*|*hook*|*claude*|*codex*|*cadrage*|*frame*) echo "workflow" ;;
    *) echo "à confirmer" ;;
  esac
}

print_active_feature_hints() {
  local limit="${1:-6}"
  local scope_filter="${2:-}"
  local index_file=""
  build_feature_index_tmp index_file 2>/dev/null || index_file=""
  if [[ -f "$index_file" ]] && command -v jq >/dev/null 2>&1; then
    jq -r --argjson limit "$limit" --arg scope_filter "$scope_filter" '
      [.features[]
        | select(.status == "active" or .status == "planned" or .status == "draft")
        | select($scope_filter == "" or .scope == $scope_filter)
        | "- `" + .path + "` — " + .scope + "/" + .id + ": " + (.title // "sans titre")
      ][0:$limit][]' "$index_file" 2>/dev/null || true
  fi
  if [[ -n "$index_file" ]]; then
    rm -f "$index_file"
  fi
  return 0
}

run_frame() {
  cd "$repo_root"
  local objective scope docs_scope docs_root hooks_line claude_line product_line first_dev_scope doc_feature_scope hints

  objective="$*"
  [[ -n "$objective" ]] || objective="cadrer la prochaine tâche"
  scope="$(infer_scope_from_text "$objective")"
  docs_scope=""
  if [[ "$scope" != "à confirmer" && -f ".ai/rules/$scope.md" ]]; then
    docs_scope="- \`.ai/rules/$scope.md\`"
  fi

  docs_root=".docs"
  if [[ -f ".ai/config.yml" ]]; then
    docs_root="$(awk -F': *' '/^docs_root:/{print $2; exit}' .ai/config.yml 2>/dev/null | tr -d '"' || true)"
    [[ -n "$docs_root" ]] || docs_root=".docs"
  fi

  hooks_line="git hooks absents"
  if [[ -d ".githooks" ]]; then
    hooks_line="git config core.hooksPath .githooks && chmod +x .githooks/*"
  fi

  claude_line="Claude non scaffoldé"
  if [[ -f ".claude/settings.json" ]]; then
    claude_line="Dans Claude Code: lancer /hooks et activer les hooks proposés"
  fi

  product_line="Créer une initiative product si le projet a un enjeu produit à tracer."
  if [[ -d "$docs_root/features/product" ]]; then
    product_line="Créer une initiative product dans \`$docs_root/features/product/<id>.md\` si la tâche porte un pari produit."
  fi

  first_dev_scope="core"
  [[ -d "$docs_root/features/front" ]] && first_dev_scope="front"
  [[ -d "$docs_root/features/back" ]] && first_dev_scope="back"
  doc_feature_scope="$first_dev_scope"
  if [[ "$scope" != "à confirmer" && -d "$docs_root/features/$scope" ]]; then
    doc_feature_scope="$scope"
  fi

  # Les skills aic-frame et aic-pilot viennent du module « procedures » : sans lui, la
  # sortie ne les conseille pas (core/noyau-et-modules).
  local frame_skill_notes="" frame_skill_next=""
  if module_installed procedures "$repo_root"; then
    frame_skill_notes=$'\n- Pour un cadrage fiable, utiliser le skill `aic-frame`, qui déclare un niveau `low|standard|high`, gère les incertitudes et peut produire un `execution_ref`.\n- Pour un audit général, un backlog de constats ou un suivi transverse, utiliser le skill `aic-pilot`.'
    frame_skill_next=$'\n- Si le cadrage doit être fiable ou durable, lancer le skill `aic-frame`.\n- Si la demande contient plusieurs bugs/features/décisions à suivre, lancer le skill `aic-pilot`.'
  fi

  cat <<EOF
## AIC Frame Bootstrap

Important :
- Cette sortie est un bootstrap de contexte, pas un cadrage critique complet.$frame_skill_notes

Objectif :
- $objective

Position recommandée :
- Utiliser la surface \`aic\` comme langage public unique.
- Cadrer avant écriture, puis créer ou mettre à jour la fiche feature avant tout \`feat:\`.

Scope primaire probable :
- $scope

Docs à lire maintenant :
- \`.ai/index.md\`
$docs_scope

Features actives candidates :
EOF
  if [[ "$scope" != "à confirmer" ]]; then
    hints="$(print_active_feature_hints 6 "$scope")"
  else
    hints="$(print_active_feature_hints 6)"
  fi
  if [[ -n "$hints" ]]; then
    printf '%s\n' "$hints"
  else
    echo "- _(aucune feature active/draft détectée)_"
  fi

  cat <<EOF

Garde-fous locaux :
- \`$hooks_line\`
- $claude_line

Plan recommandé :
1. Reformuler le résultat attendu, les non-goals et le goulot probable.
2. Confirmer le scope primaire ; si plusieurs scopes sont nécessaires, préparer un HANDOFF.
3. Charger uniquement les règles et fiches liées au scope ou aux fichiers ciblés.
4. Documenter la feature dans \`$docs_root/features/$doc_feature_scope/<id>.md\` si le changement ajoute/modifie du comportement.
5. Lancer les checks adaptés avant sortie.

Validation :
- Acceptance : comportement observable nommé avant écriture.
- Checks : \`bash .ai/scripts/aic.sh review\`, puis \`bash .ai/scripts/aic.sh ship\`.
- Doc impact : fiche feature \`$docs_root/features/$doc_feature_scope/<id>.md\` si comportement modifié ; $product_line

Prochaine action minimale :
- Si le changement est simple et clair, créer ou mettre à jour la fiche feature.$frame_skill_next
- Si le vrai blocage est incertain, lancer \`bash .ai/scripts/aic.sh diagnose "$objective"\`.
EOF
}

run_status() {
  cd "$repo_root"

  local index_file total draft planned active blocked done staged modified hooks_path git_hooks claude_hooks staged_label

  build_feature_index_tmp index_file 2>/dev/null || index_file=""

  total=0
  draft=0
  planned=0
  active=0
  blocked=0
  done=0
  if [[ -f "$index_file" ]] && command -v jq >/dev/null 2>&1; then
    total=$(jq '[.features[]] | length' "$index_file" 2>/dev/null || echo 0)
    draft=$(jq '[.features[] | select(.status == "draft")] | length' "$index_file" 2>/dev/null || echo 0)
    active=$(jq '[.features[] | select(.status == "active")] | length' "$index_file" 2>/dev/null || echo 0)
    planned=$(jq '[.features[] | select(.status == "planned")] | length' "$index_file" 2>/dev/null || echo 0)
    done=$(jq '[.features[] | select(.status == "done")] | length' "$index_file" 2>/dev/null || echo 0)
    blocked=$(jq '[.features[] | select((.progress.phase // "") == "blocked")] | length' "$index_file" 2>/dev/null || echo 0)
  fi

  staged=0
  modified=0
  hooks_path=""
  staged=$(staged_count)
  modified=$(modified_count)
  staged_label="$(vcs_staged_label)"
  if inside_git_repo; then
    hooks_path=$(git config --get core.hooksPath 2>/dev/null || true)
  fi

  git_hooks="n/a ($(vcs_provider))"
  if [[ "$(vcs_provider)" == "git" && -d ".githooks" ]]; then
    if [[ "$hooks_path" == ".githooks" && -x ".githooks/pre-commit" && -x ".githooks/commit-msg" ]]; then
      git_hooks="OK"
    else
      git_hooks="à activer"
    fi
  fi

  claude_hooks="absents"
  if [[ -f ".claude/settings.json" ]]; then
    if grep -q "UserPromptSubmit" ".claude/settings.json" && grep -q "PreToolUse" ".claude/settings.json"; then
      claude_hooks="configurés"
    else
      claude_hooks="incomplets"
    fi
  fi

  local check_features check_shims check_product freshness coverage measure_total next_action
  check_features=$(status_label bash "$script_dir/check-features.sh" --no-write)
  check_shims=$(status_label bash "$script_dir/check-shims.sh")
  check_product=$(status_label bash "$script_dir/check-product-links.sh")
  coverage=$(status_label bash "$script_dir/check-feature-coverage.sh")
  freshness="OK"
  if [[ "$staged" -gt 0 ]]; then
    freshness=$(status_label bash "$script_dir/check-feature-freshness.sh" --staged --strict)
  fi

  measure_total=$(bash "$script_dir/measure-context-size.sh" 2>/dev/null | awk '/total[[:space:]]+chars=/{print $2 " " $3}' | sed -n 1p)
  [[ -n "$measure_total" ]] || measure_total="n/a"

  next_action="Travailler normalement ; avant commit, lance: bash .ai/scripts/aic.sh review"
  if [[ "$check_features" != "OK" ]]; then
    next_action="Corriger les frontmatter: bash .ai/scripts/check-features.sh --no-write"
  elif [[ "$check_shims" != "OK" ]]; then
    next_action="Réparer les shims: bash .ai/scripts/check-shims.sh"
  elif [[ "$check_product" != "OK" ]]; then
    next_action="Relire les liens produit: bash .ai/scripts/aic.sh product-status"
  elif [[ "$freshness" != "OK" ]]; then
    next_action="Mettre à jour les fiches feature dans le delta $(vcs_staged_label): bash .ai/scripts/check-feature-freshness.sh --staged --strict"
  elif [[ "$coverage" != "OK" ]]; then
    next_action="Relier les fichiers orphelins à des touches: bash .ai/scripts/check-feature-coverage.sh"
  elif [[ "$staged" -gt 0 ]]; then
    next_action="Relire le delta $(vcs_staged_label): bash .ai/scripts/aic.sh review --staged"
  elif [[ "$modified" -gt 0 ]]; then
    next_action="Associer les docs au code dans le delta, puis lancer: bash .ai/scripts/aic.sh review"
  elif [[ "$active" -eq 0 && "$draft" -eq 0 && "$planned" -eq 0 ]]; then
    next_action="Créer la première fiche en partant de $(infer_docs_root)/FEATURE_TEMPLATE.md"
    if module_installed procedures; then
      next_action="Créer ou cadrer la première feature: /aic-frame ou .ai/workflows/feature-new.md"
    fi
  fi

  cat <<EOF
AI Context Status

Features
- total   : $total
- active  : $active
- planned : $planned
- draft   : $draft
- blocked : $blocked
- done    : $done

Delta
- fichiers modifiés : $modified
- fichiers $staged_label : $staged

Runtime
- git hooks    : $git_hooks
- Claude hooks : $claude_hooks
- reminder     : $measure_total

Checks
- features          : $check_features
- shims             : $check_shims
- product links     : $check_product
- freshness $staged_label : $freshness
- coverage          : $coverage

Prochaine action minimale
- $next_action
EOF
  if [[ -n "$index_file" ]]; then
    rm -f "$index_file"
  fi
  return 0
}

run_diagnose() {
  cd "$repo_root"
  local symptom scope docs_scope
  symptom="$*"
  [[ -n "$symptom" ]] || symptom="blocage non précisé"

  scope="$(infer_scope_from_text "$symptom")"
  docs_scope=""
  if [[ "$scope" != "à confirmer" && -f ".ai/rules/$scope.md" ]]; then
    docs_scope="- \`.ai/rules/$scope.md\`"
  fi

  cat <<EOF
## AIC Diagnose

Symptôme :
- $symptom

Goulot probable :
- À confirmer par les données locales avant d'éditer.

Scope primaire probable :
- $scope

Docs à lire maintenant :
- \`.ai/index.md\`
$docs_scope

Features actives candidates :
EOF
  if [[ "$scope" != "à confirmer" ]]; then
    hints="$(print_active_feature_hints 6 "$scope")"
  else
    hints="$(print_active_feature_hints 6)"
  fi
  if [[ -n "$hints" ]]; then
    printf '%s\n' "$hints"
  else
    echo "- _(aucune feature active/draft détectée)_"
  fi
  cat <<'EOF'

Diagnostic initial :
- Vérifier si la demande est une feature, un bug, une dette, une doc drift ou un symptôme.
- Ne pas valider l'auto-diagnostic sans preuve locale.
- Si le vrai problème est documentaire, utiliser `document-feature`.
- Si le vrai problème est dans le delta, utiliser `review`.
- Si la sortie est proche, utiliser `ship`.

Questions de validation :
- Quel est le comportement observable attendu ?
- Quelle contrainte métier ou technique ne doit pas être cassée ?
- Quel test ou preuve rend la tâche terminée ?

Prochaine action minimale :
- Nommer le premier fichier ou la première fiche concernée, puis relancer `bash .ai/scripts/aic.sh document-feature <path>`.
EOF
}

run_document_feature() {
  cd "$repo_root"
  local target="${1:-}"
  if [[ -n "$target" ]]; then
    shift || true
    exec bash "$script_dir/features-for-path.sh" --with-docs "$target" "$@"
  fi

  cat <<'EOF'
## AIC Document Feature

Objectif :
- Identifier les fiches `.docs/features/**` à mettre à jour avant commit.

Delta courant :
EOF
  if [[ "$(vcs_provider)" != "none" ]]; then
    if [[ "$(staged_count)" -gt 0 ]]; then
      echo "- mode: $(vcs_staged_label)"
    else
      echo "- mode: worktree"
    fi
    changed="$(changed_files_for_report)"
    if [[ -n "$changed" ]]; then
      printf '%s\n' "$changed" | sed 's/^/- /'
    else
      echo "- _(aucun fichier modifié)_"
    fi
  else
    echo "- _(aucun provider VCS disponible dans ce dossier)_"
  fi

  echo
  echo "Analyse feature :"
  if [[ "$(vcs_provider)" != "none" ]]; then
    args="$(review_args_for_current_delta)"
    if [[ -n "$args" ]]; then
      bash "$script_dir/review-delta.sh" "$args" | sed 's/^/> /' || true
    else
      bash "$script_dir/review-delta.sh" | sed 's/^/> /' || true
    fi
  else
    echo "- Provider VCS indisponible ; utiliser \`bash .ai/scripts/aic.sh document-feature <path>\` fichier par fichier."
  fi

  cat <<'EOF'

Prochaine action minimale :
- Mettre à jour puis stager la fiche feature ou son worklog pour chaque feature directe impactée.
EOF
}

run_repair() {
  cd "$repo_root"
  local apply="no"
  for arg in "$@"; do
    case "$arg" in
      --apply) apply="yes" ;;
      -h|--help)
        echo "Usage: bash .ai/scripts/aic.sh repair [--apply]"
        exit 0
        ;;
      *)
        echo "Argument inconnu: $arg" >&2
        exit 2
        ;;
    esac
  done

  if [[ "$apply" == "yes" ]]; then
    bash "$script_dir/build-feature-index.sh" --write >/dev/null
  fi

  local check_features check_shims check_product coverage freshness staged staged_label
  check_features=$(status_label bash "$script_dir/check-features.sh" --no-write)
  check_shims=$(status_label bash "$script_dir/check-shims.sh")
  check_product=$(status_label bash "$script_dir/check-product-links.sh")
  coverage=$(status_label bash "$script_dir/check-feature-coverage.sh")
  staged="$(staged_count)"
  staged_label="$(vcs_staged_label)"
  freshness="OK"
  if [[ "$staged" -gt 0 ]]; then
    freshness=$(status_label bash "$script_dir/check-feature-freshness.sh" --staged --strict)
  fi

  cat <<EOF
## Repair Plan

Mode :
- apply: $apply
- fichiers $staged_label: $staged

Checks :
- features: $check_features
- shims: $check_shims
- product links: $check_product
- coverage: $coverage
- freshness $staged_label: $freshness

Actions recommandées :
EOF
  [[ "$check_features" != "OK" ]] && echo "- Corriger les frontmatter: \`bash .ai/scripts/check-features.sh --no-write\`"
  [[ "$check_shims" != "OK" ]] && echo "- Réparer les shims racine depuis \`.ai/index.md\`: \`bash .ai/scripts/check-shims.sh\`"
  [[ "$check_product" != "OK" ]] && echo "- Corriger les liens produit: \`bash .ai/scripts/check-product-links.sh --strict\`"
  [[ "$coverage" != "OK" ]] && echo "- Ajouter/ajuster les \`touches:\` ou créer une fiche feature pour les orphelins."
  [[ "$freshness" != "OK" ]] && echo "- Ajouter la fiche/worklog de chaque feature impactée au delta $(vcs_staged_label): \`bash .ai/scripts/check-feature-freshness.sh --staged --strict\`"
  if [[ "$check_features$check_shims$check_product$coverage$freshness" == "OKOKOKOKOK" ]]; then
    echo "- Aucun correctif structurel détecté."
  fi

  cat <<'EOF'

Prochaine action minimale :
- Lancer `bash .ai/scripts/aic.sh document-feature` pour vérifier la documentation du delta courant.
EOF
}

# Contrôles structurels de la validation de livraison, seule liste du dépôt
# (.ai/workflows/quality-gate.md, Phase 1) : nature | constat | script et options.
# - nature : « bloquant », code non nul => ❌ ; « informatif » et « indicatif »,
#   jamais ❌, un constat donne ⚠️ ou ℹ️ ; « source », bloquant, ligne omise si le
#   script est absent (outillage du dépôt source du gabarit).
# - constat : motif d'une ligne qui signale un constat malgré un code 0, quand le
#   script ne pose pas lui-même le signe ⚠.
structural_checks() {
  cat <<'EOF'
bloquant||check-shims.sh
bloquant||check-skills-parity.sh
bloquant||check-agent-config.sh
bloquant||check-ai-references.sh
bloquant||check-features.sh --no-write
bloquant||check-feature-docs.sh
informatif|^    - |check-feature-coverage.sh
informatif|^    - |check-feature-freshness.sh --worktree --warn
indicatif|^    - |check-touches-breadth.sh
informatif|^    - |check-product-links.sh
bloquant|^- |aic.sh knowledge check-links --gate --copies --reviews --changed
source||check-dogfood-drift.sh
source||check-text-hygiene.sh
EOF
}

# Lance tous les contrôles dans l'ordre, sans s'arrêter au premier échec, imprime
# leur tableau ligne à ligne, puis un extrait des sorties ❌ et ⚠️. Compte les ❌ dans
# `blocking_failures` (posée par l'appelant, à lancer hors de $(…)) ; rend toujours 0.
run_structural_checks() {
  local nature finding check out rc state detail pattern excerpts="" i
  local -a natures=() findings=() checks=()
  echo "| Contrôle | Nature | État | Détail |"
  echo "|---|---|---|---|"
  # Lire d'abord, écrire ensuite : avec Bash 3.2, une boucle qui écrit dans un tube
  # pendant que son propre processus enfant se termine perd son écriture
  # (« Interrupted system call ») et une ligne du tableau disparaît.
  while IFS='|' read -r nature finding check; do
    natures+=("$nature") findings+=("$finding") checks+=("$check")
  done < <(structural_checks)
  for ((i = 0; i < ${#checks[@]}; i++)); do
    nature="${natures[i]}" finding="${findings[i]}" check="${checks[i]}"
    [[ "$check" != "aic.sh knowledge "* ]] || module_installed inter-depots || continue
    if [[ "$nature" == source ]]; then
      [[ -f "$script_dir/${check%% *}" ]] || continue
      nature=bloquant
    fi
    pattern="⚠${finding:+|$finding}"
    rc=0
    # shellcheck disable=SC2086 # les options de la liste sont séparées par des espaces
    out="$(bash "$script_dir/"$check 2>&1 </dev/null)" || rc=$?
    out="$(sed $'s/\x1b\\[[0-9;]*m//g' <<<"$out")"
    detail="$(awk 'NF { last = $0 } END { sub(/^[[:space:]]+/, "", last); gsub(/\|/, "/", last); print last }' <<<"$out")"
    state="✅"
    if [[ "$rc" -ne 0 ]]; then
      state="⚠️"
      if [[ "$nature" == bloquant ]]; then
        state="❌"
        blocking_failures=$((blocking_failures + 1))
      fi
      detail="code $rc ; $detail"
    elif grep -E "$pattern" >/dev/null <<<"$out"; then
      state="⚠️"
      [[ "$nature" == indicatif ]] && state="ℹ️"
      detail="$(grep -cE "$pattern" <<<"$out") ligne(s) de constat ; $detail"
    fi
    echo "| $check | $nature | $state | $detail |"
    if [[ "$state" == "❌" || "$state" == "⚠️" ]]; then
      excerpts+=$'\n'"$state $check (sortie complète : bash .ai/scripts/$check)"$'\n'
      excerpts+="$(awk '!NF || /✓/ { next } ++n <= 40 { print "> " $0 } END { if (n > 40) print "> … " n - 40 " ligne(s) de plus" }' <<<"$out")"$'\n'
    fi
  done
  printf '%s' "$excerpts"
}

# Fiche nommée (quality-gate, Phase 3), seulement si `aic.sh ship <scope/id>` la désigne.
# Un blocage ouvert refuse (compté dans `blocking_failures`) ; une phase hors test,
# review ou done, un journal sans entrée datée sur 14 jours ou une fiche introuvable
# se signalent seulement.
check_named_feature() {
  local ref="$1" index_file="" path phase blockers wl last_date last_epoch
  echo "Fiche nommée $ref :"
  command -v jq >/dev/null 2>&1 || { echo "- ⚠️ jq absent : fiche non lue"; return 0; }
  build_feature_index_tmp index_file 2>/dev/null || { echo "- ⚠️ index des fiches indisponible"; return 0; }
  path="$(jq -r --arg ref "$ref" '.features[] | select(.scope + "/" + .id == $ref) | .path' "$index_file" | sed -n 1p)"
  phase="$(jq -r --arg ref "$ref" '.features[] | select(.scope + "/" + .id == $ref) | .progress.phase // ""' "$index_file" | sed -n 1p)"
  blockers="$(jq -r --arg ref "$ref" '.features[] | select(.scope + "/" + .id == $ref) | (.progress.blockers // [])[]' "$index_file")"
  rm -f "$index_file"
  if [[ -z "$path" ]]; then
    echo "- ⚠️ fiche introuvable dans l'index"
    return 0
  fi
  if [[ -n "$blockers" ]]; then
    echo "- ❌ blocage ouvert (no-go) :"
    sed 's/^/    - /' <<<"$blockers"
    blocking_failures=$((blocking_failures + 1))
  else
    echo "- ✅ aucun blocage ouvert"
  fi
  case "$phase" in
    test|review|done) echo "- ✅ phase $phase" ;;
    *) echo "- ⚠️ phase '${phase:-vide}' : fiche pas assez avancée pour la livraison (attendu : test, review ou done)" ;;
  esac
  wl="${path%.md}.worklog.md"
  last_date="$(grep -oE '^(## |- )20[0-9]{2}-[0-9]{2}-[0-9]{2}' "$wl" 2>/dev/null | grep -oE '20[0-9]{2}-[0-9]{2}-[0-9]{2}' | sort | tail -1 || true)"
  last_epoch=""
  [[ -n "$last_date" ]] && last_epoch="$(jq -n -r --arg d "${last_date}T00:00:00Z" '$d | fromdateiso8601' 2>/dev/null || true)"
  if [[ -z "$last_epoch" ]]; then
    echo "- ⚠️ journal sans entrée datée lisible"
  elif (( $(date +%s) - last_epoch > 14 * 86400 )); then
    echo "- ⚠️ journal : dernière entrée du $last_date, plus de 14 jours"
  else
    echo "- ✅ journal : dernière entrée du $last_date"
  fi
}

# Sans fiche nommée : signale, sans jamais refuser, les blocages ouverts des fiches dont la
# fiche ou le journal est indexé. La fraîcheur exige déjà une trace chez chaque propriétaire
# d'un fichier livré : ces traces désignent les fiches touchées. Rien à signaler : aucune sortie.
warn_staged_blockers() {
  local index_file="" found
  command -v jq >/dev/null 2>&1 || return 0
  build_feature_index_tmp index_file 2>/dev/null || return 0
  found="$(vcs_staged_paths | jq -Rrs --slurpfile index "$index_file" '
    split("\n") as $staged | $index[0].features[]
    | select((.progress.blockers // []) | length > 0)
    | select(.path as $p | [$p, ($p | sub("\\.md$"; ".worklog.md"))] | any(. as $q | $staged | index($q)))
    | "- ⚠️ \(.scope)/\(.id) : " + (.progress.blockers | map(tostring) | join(" ; ") | .[0:200])
  ' 2>/dev/null || true)"
  rm -f "$index_file"
  [[ -z "$found" ]] || printf '\nBlocages ouverts des fiches indexées (signalés, pas refusés) :\n%s\n' "$found"
}

run_ship() {
  cd "$repo_root"
  local next_phase freshness measure_total staged modified commit_hint staged_paths staged_label
  local scope_id="${1:-}" evidence_line baseline_line barrier_lines
  local evidence_args=() blocking_failures=0
  staged="$(staged_count)"
  staged_label="$(vcs_staged_label)"
  modified=$(modified_count)
  freshness="OK"
  if [[ "$staged" -gt 0 ]]; then
    freshness=$(status_label bash "$script_dir/check-feature-freshness.sh" --staged --strict)
  fi
  # Preuves du plancher qualité (quality/review-evidence-gate) : état seulement.
  # Le refus de GO est porté par le workflow aic-ship : ces deux lignes ne changent
  # pas le code de retour, et ce rapport ne rejoue jamais la suite complète (`--plan` ne lance rien).
  [[ "$staged" -gt 0 ]] && evidence_args+=(--staged)
  evidence_line="$(bash "$script_dir/check-review-evidence.sh" ${scope_id:+"$scope_id"} ${evidence_args[@]+"${evidence_args[@]}"} --warn 2>/dev/null | sed -n 1p || true)"
  [[ -n "$evidence_line" ]] || evidence_line="REVIEW_EVIDENCE: indisponible"
  baseline_line="$(bash "$script_dir/check-baseline-regression.sh" --plan 2>/dev/null | sed -n 1p || true)"
  [[ -n "$baseline_line" ]] || baseline_line="BASELINE: indisponible"
  measure_total=$(bash "$script_dir/measure-context-size.sh" 2>/dev/null | awk '/total[[:space:]]+chars=/{print $2 " " $3}' | sed -n 1p)
  [[ -n "$measure_total" ]] || measure_total="n/a"

  next_phase="lancer la suite de tests du projet avant de livrer."
  if module_installed procedures; then
    next_phase="poursuivre \`.ai/workflows/quality-gate.md\` (les phases suivantes restent à jouer)."
  fi
  commit_hint="chore: mettre à jour ai context"
  staged_paths="$(vcs_staged_paths)"
  if [[ -n "$staged_paths" ]] && ! grep -Evq '^(README\.md|README_AI_CONTEXT\.md|CHANGELOG\.md|MIGRATION\.md|CONTRIBUTING\.md|PROJECT_STATE\.md|AUDIT_[^/]+\.md|docs/|\.docs/features/|template/README\.md\.jinja|template/README_AI_CONTEXT\.md\.jinja|template/\{\{docs_root\}\}/)' <<<"$staged_paths"; then
    commit_hint="docs: mettre à jour la documentation ai context"
  fi

  cat <<EOF
## AIC Ship

Delta :
- fichiers modifiés: $modified
- fichiers $staged_label: $staged
- reminder: $measure_total

Contrôles structurels :

EOF
  run_structural_checks
  if [[ -n "$scope_id" ]]; then
    echo
    check_named_feature "$scope_id"
  elif [[ "$staged" -gt 0 ]]; then
    warn_staged_blockers
  fi
  cat <<EOF

Autres contrôles :
- freshness $staged_label: $freshness

Preuves (bloquantes pour GO dans aic-ship) :
- revue du delta: $evidence_line
- non-régression: $baseline_line

Barrière de livraison (n'entre pas dans le code de sortie) :
EOF
  # Contenu indexé s'il y en a, sinon ce que l'envoi de la branche publierait ; TFVC : changements en attente.
  barrier_lines="$(bash "$script_dir/check-delivery-barrier.sh" check "$([[ "$staged" -gt 0 || "$(vcs_provider)" == tfvc ]] && echo --staged || echo --envoi)" 2>&1 </dev/null || true)"
  sed 's/^/> /' <<< "${barrier_lines:-BARRIERE: indisponible}"
  cat <<EOF

Fichiers :
EOF
  files="$(changed_files_for_report)"
  if [[ -n "$files" ]]; then
    printf '%s\n' "$files" | sed 's/^/- /'
  else
    echo "- _(aucun fichier modifié détecté)_"
  fi

  echo
  echo "Review delta :"
  if [[ "$(vcs_provider)" != "none" ]]; then
    args="$(review_args_for_current_delta)"
    if [[ -n "$args" ]]; then
      bash "$script_dir/review-delta.sh" "$args" | sed 's/^/> /' || true
    else
      bash "$script_dir/review-delta.sh" | sed 's/^/> /' || true
    fi
  else
    echo "- Provider VCS indisponible ; rapport limité aux checks locaux."
  fi

  cat <<EOF

Commit proposé :
- \`$commit_hint\`

Prochaine action minimale :
- Traiter le premier ❌ ou ATTENTION ci-dessus ; sinon $next_phase
EOF
  # Rapport complet d'abord, verdict des contrôles bloquants ensuite.
  [[ "$blocking_failures" -eq 0 ]]
}

# _dev_config_source <section> <key> [ENV_VAR] — d'où vient la valeur lue par
# project_config_scalar (même précédence), pour l'afficher sans la recopier.
_dev_config_source() {
  local section="$1" key="$2" env_name="${3:-}"
  if [[ -n "$env_name" && -n "${!env_name+x}" ]]; then
    printf 'variable %s' "$env_name"
  elif _config_file_has_key ".ai/project/config.yml" "$section" "$key"; then
    printf '.ai/project/config.yml'
  elif _config_file_has_key ".ai/config.yml" "$section" "$key"; then
    printf '.ai/config.yml'
  else
    printf 'non configuré'
  fi
}

# _dev_args_label <valeur> <section> <clé> <VAR> — « — » si absent, texte dédié si
# explicitement vide (le cockpit n'applique alors pas ses variables AI_DEBATE_*_ARGS).
_dev_args_label() {
  if [[ -n "$1" ]]; then
    printf '%s' "$1"
  elif project_config_has "$2" "$3" "$4" "$repo_root"; then
    printf '(vide explicite : le cockpit ignore ses variables AI_DEBATE_*_ARGS)'
  else
    printf '—'
  fi
}

# Anciennes clés seules pour ce niveau : aic-dev-probe.sh les refuse en code 40
# (aucun modèle qualifié pour la revue adverse).
_dev_review_level_legacy_only() {
  ! project_config_has debate "review_$1" "" "$repo_root" && {
    project_config_has debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS "$repo_root" ||
    project_config_has debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS "$repo_root";
  }
}

_dev_review_candidates_label() {
  local level="$1" key="review_$1" rows
  if _dev_review_level_legacy_only "$level"; then
    printf 'ATTENTION : anciennes clés seules, refusées par la sonde (code 40) ; configurer debate.%s' "$key"
    return 0
  fi
  rows="$(debate_review_candidates "$level" "$repo_root")"
  if [[ -z "$rows" ]]; then printf '(liste vide : aucun candidat)'
  else printf '%s\n' "$rows" | awk 'BEGIN{first=1} { if (!first) printf " → "; printf "%s", $0; first=0 }'; fi
}

# _dev_unattended_label : dans _lib.sh depuis le lot 5 de workflow/aic-dev-chantier-autonome
# (check-review-evidence.sh et dev-batch.sh lisent aussi l'option) ; seule lecture de la variable.

# run_dev — préconditions et configuration d'aic-dev (workflow/aic-dev-skill).
# Lecture seule : rien n'est lancé hormis `ai-debate contract-version` quand le
# cockpit est joignable ; rend toujours 0 (pour le smoke).
run_dev() (
  cd "$repo_root"
  # shellcheck source=_lib.sh
  . "$script_dir/_lib.sh"
  local cockpit codex_args claude_args max_turns timeout_seconds grid_version pr_cmd provider cockpit_dir="" cockpit_executable=0
  local max_iterations max_iterations_line
  local contract="" contract_line cockpit_line pr_line vcs_line verdict reason=""
  local baseline_out baseline_line baseline_reason baseline_code
  cockpit="$(project_config_scalar debate cockpit_path AI_CONTEXT_DEBATE_COCKPIT "$repo_root")"
  codex_args="$(project_config_scalar debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS "$repo_root")"
  claude_args="$(project_config_scalar debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS "$repo_root")"
  max_turns="$(debate_max_turns "$repo_root")"
  timeout_seconds="$(debate_timeout_seconds "$repo_root")"
  grid_version="$(debate_grid_version "$repo_root")"
  # Plafond par discussion : une valeur illisible n'est jamais remplacée par le défaut.
  if max_iterations="$(debate_max_iterations "$repo_root" 2>/dev/null)"; then
    max_iterations_line="$max_iterations ($(_dev_config_source debate max_iterations), défaut 8, plafond par discussion, minimum 5)"
  else
    max_iterations_line="ATTENTION : « $(project_config_scalar debate max_iterations "" "$repo_root") » illisible (entier au moins égal à 5 attendu)"
  fi
  pr_cmd="$(project_config_scalar delivery pr_create_cmd "" "$repo_root")"
  provider="$(vcs_provider)"

  if [[ -n "$cockpit" ]]; then
    case "$cockpit" in
      "~"|"~/"*) cockpit_dir="$HOME${cockpit#\~}" ;;
      /*|[A-Za-z]:[\\/]*) cockpit_dir="$cockpit" ;;
      *)         cockpit_dir="$repo_root/$cockpit" ;;
    esac
  fi

  if [[ "$provider" == "git" ]]; then
    vcs_line="git — OK"
  else
    vcs_line="$provider — ATTENTION : aic-dev exige git (branche et PR)"
    reason="VCS $provider sans branche ni PR"
  fi

  if [[ -z "$cockpit" ]]; then
    cockpit_line="non configuré — sonde directe des CLI"
    contract_line="sans objet (revue adverse, sans débat)"
  elif [[ ! -x "$cockpit_dir/bin/ai-debate" ]]; then
    cockpit_line="ATTENTION : $cockpit_dir/bin/ai-debate introuvable ou non exécutable — sonde directe des CLI"
    contract_line="sans objet (revue adverse, sans débat)"
  else
    cockpit_executable=1
    cockpit_line="OK ($cockpit_dir)"
    contract="$(cd "$cockpit_dir" && "$cockpit_dir/bin/ai-debate" contract-version 2>/dev/null | sed -n 1p || true)"
    if [[ "$contract" == "ai-debate-contract 1" ]]; then
      contract_line="OK ($contract)"
      # Précondition 4 de dev.md : la grille choisie (défaut 3) doit exister dans le cockpit.
      if [[ ! -f "$cockpit_dir/.ai-debate/grids/v$grid_version.md" ]]; then
        contract_line="$contract_line ; ATTENTION : grille .ai-debate/grids/v$grid_version.md absente"
      fi
    else
      contract_line="ATTENTION : lu « ${contract:-rien} », attendu « ai-debate-contract 1 »"
    fi
  fi

  # Non-régression (précondition 8 de dev.md) : sur un dépôt qui contient du code, une
  # suite complète non configurée ou non jouable interdit la proposition autonome.
  if [[ -f "$script_dir/check-baseline-regression.sh" ]]; then
    baseline_out="$(bash "$script_dir/check-baseline-regression.sh" --plan 2>/dev/null | sed -n 1p || true)"
    case "$baseline_out" in
      "BASELINE: planned"*)
        baseline_line="OK ($baseline_out)" ;;
      "BASELINE: skipped"*)
        baseline_reason="$(printf '%s\n' "$baseline_out" | sed -n 's/.*reason=\([^ ]*\).*/\1/p')"
        baseline_code="$(printf '%s\n' "$baseline_out" | sed -n 's/.* code=\([^ ]*\).*/\1/p')"
        if [[ "$baseline_code" == "absent" ]]; then
          baseline_line="non vérifiée, dépôt documentaire ($baseline_out)"
        else
          baseline_line="ATTENTION : $baseline_out (dépôt qui contient du code)"
          if [[ "$baseline_reason" == "quality.full_test_cmd-absent" ]]; then
            reason="${reason:-commande de suite complète absente}"
          else
            reason="${reason:-non-régression non vérifiable, ${baseline_reason:-raison inconnue}}"
          fi
        fi ;;
      *)
        baseline_line="ATTENTION : lu « ${baseline_out:-rien} »"
        reason="${reason:-non-régression non vérifiable, sortie illisible}" ;;
    esac
  else
    baseline_line="ATTENTION : check-baseline-regression.sh introuvable"
    reason="${reason:-non-régression non vérifiable, script absent}"
  fi

  # Anciennes clés sans liste explicite : la sonde refuserait ces niveaux, et la
  # revue adverse n'aurait aucun modèle qualifié. Le dire avant toute proposition.
  local legacy_missing="" legacy_level
  for legacy_level in trivial standard risky; do
    if _dev_review_level_legacy_only "$legacy_level"; then
      legacy_missing="${legacy_missing:+$legacy_missing }debate.review_$legacy_level"
    fi
  done
  if [[ -n "$legacy_missing" ]]; then
    reason="${reason:-anciennes clés debate.codex_args/claude_args sans debate.review_<niveau> : configurer $legacy_missing}"
  fi

  if [[ -n "$pr_cmd" ]]; then
    pr_line="delivery.pr_create_cmd configuré : la PR est ouverte par cette commande"
  else
    pr_line="aucune commande configurée : branche poussée, fichier de description de PR prêt, ouverture par un humain"
  fi

  if [[ -z "$reason" ]]; then
    verdict="Préconditions locales OK : \`Exécution : aic-dev\` proposable si la fiche est prête."
  else
    verdict="Préconditions locales non réunies : \`Exécution : en session (raison : $reason)\`."
  fi

  cat <<EOF
## AIC Dev

\`dev\` ne lance rien. Le run autonome part du skill \`aic-dev\` (procédure
\`.ai/workflows/dev.md\`), après un \`go\` sur une proposition portant
\`Exécution : aic-dev\`.

Préconditions vérifiables ici :
- VCS : $vcs_line
- cockpit AI Debate : $cockpit_line
- contrat du cockpit : $contract_line
- usage du cockpit : contrôles du cockpit différés jusqu'au choix effectif du débat risky
- ouverture de la PR : $pr_line
- non-régression : $baseline_line

Contrôlées par le skill au moment du run (rien n'est exécuté ici) :
- fiche : \`check-feature-docs.sh --strict <scope/id>\` vert, phase spec ou implement, un seul scope, fiche présente dans la base d'intégration
- sonde des candidats : \`aic-dev-probe.sh --level=<niveau> --author=<agent>\` ; un seul répondant suffit, aucun répondant est un cas D avec remédiation exacte

Configuration lue :
- debate.cockpit_path : ${cockpit:-—} ($(_dev_config_source debate cockpit_path AI_CONTEXT_DEBATE_COCKPIT))
- debate.codex_args : $(_dev_args_label "$codex_args" debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS) ($(_dev_config_source debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS))
- debate.claude_args : $(_dev_args_label "$claude_args" debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS) ($(_dev_config_source debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS))
- debate.review_trivial : $(_dev_review_candidates_label trivial)
- debate.review_standard : $(_dev_review_candidates_label standard)
- debate.review_risky : $(_dev_review_candidates_label risky)
- debate.max_turns : $max_turns ($(_dev_config_source debate max_turns), défaut 10, budget par run)
- debate.max_iterations : $max_iterations_line
- debate.timeout_seconds : $timeout_seconds ($(_dev_config_source debate timeout_seconds AI_CONTEXT_DEBATE_TIMEOUT), défaut 900, délai par tour)
- debate.grid_version : $grid_version ($(_dev_config_source debate grid_version AI_CONTEXT_DEBATE_GRID_VERSION), défaut 3)
- delivery.pr_create_cmd : ${pr_cmd:-—}

Option de chantier autonome (variable d'environnement seule, jamais un fichier) :
- AI_CONTEXT_DEV_UNATTENDED : $(_dev_unattended_label)

$verdict
EOF
  return 0
)

# _dev_launch_usage / run_dev_launch — lancement d'un chantier autonome
# (workflow/aic-dev-chantier-autonome, lot 3 ; décisions 14, 17 et 27 du cadrage).
# Vérifie toutes les conditions du contrat « Conditions d'activation » de la fiche
# et annonce le chantier. Ne crée rien, ni en cas de refus ni en cas de succès :
# la planification (aic-dev-plan) crée le dossier du chantier, sa branche de suivi
# et sa PR en brouillon. N'interroge pas le serveur distant (aucun git fetch) :
# les branches distantes sont celles que le dépôt connaît déjà.
# Codes : 0 conditions réunies ; 2 usage invalide ; 3 option éteinte ;
# 4 au moins une condition non réunie.
_dev_launch_usage() {
  cat <<'EOF'
Usage : bash .ai/scripts/aic.sh dev launch <nom-court> <scope/id> [<scope/id>...] [--base=<branche>]

Vérifie, avant toute création, les conditions de lancement d'un chantier autonome
(option allumée par AI_CONTEXT_DEV_UNATTENDED=1), puis annonce son identifiant
<AAAA-MM-JJ>-<nom-court> et sa branche de suivi aic/batch-<identifiant>.
La commande ne crée rien : la planification (aic-dev-plan) crée ensuite le dossier,
la branche de suivi et sa PR en brouillon.

  <nom-court>      minuscules, chiffres et tirets (exemple : export-abonnes)
  <scope/id>       chaque fiche du chantier, au moins une
  --base=<branche> branche d'intégration ; défaut : origin/HEAD, sinon main

Codes : 0 conditions réunies ; 2 usage invalide ; 3 option éteinte ;
4 au moins une condition non réunie (chacune est nommée).
EOF
}

_dev_launch_ok() { printf -- '- %s : OK (%s)\n' "$1" "$2"; }
# Incrémente `failures`, locale de run_dev_launch (portée dynamique de bash).
_dev_launch_refused() { printf -- '- %s : REFUS — %s\n' "$1" "$2"; failures=$((failures + 1)); }

run_dev_launch() (
  cd "$repo_root"
  # shellcheck source=_lib.sh
  . "$script_dir/_lib.sh"
  local arg slug="" base="" feature nb_features=0 failures=0 option_label batch_id tracking_branch
  local provider git_ok=0 base_ref="" base_tree="" base_extracted=0 base_copy_dir="" base_copy_err base_copy_cause="" baseline_out baseline_code baseline_reason
  local probe_out probe_rc pr_cmd pr_draft rel phase strict_out scopes_out taken ref yq_version
  local -a features=()
  for arg in "$@"; do
    case "$arg" in
      -h|--help) _dev_launch_usage; return 0 ;;
      --base=*) base="${arg#--base=}" ;;
      -*) printf 'aic.sh dev launch : option inconnue « %s »\n\n' "$arg" >&2; _dev_launch_usage >&2; return 2 ;;
      *)
        if [[ -z "$slug" ]]; then slug="$arg"
        else features+=("$arg"); nb_features=$((nb_features + 1)); fi ;;
    esac
  done
  if [[ -z "$slug" || "$nb_features" -eq 0 ]]; then
    printf 'aic.sh dev launch : un nom court et au moins une fiche sont attendus\n\n' >&2
    _dev_launch_usage >&2
    return 2
  fi
  if [[ ! "$slug" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
    printf 'aic.sh dev launch : nom court « %s » invalide (minuscules, chiffres et tirets)\n' "$slug" >&2
    return 2
  fi
  for feature in "${features[@]}"; do
    if [[ ! "$feature" =~ ^[a-z0-9][a-z0-9-]*/[a-z0-9][a-z0-9-]*$ ]]; then
      printf 'aic.sh dev launch : fiche « %s » invalide (forme <scope>/<id> attendue)\n' "$feature" >&2
      return 2
    fi
  done

  # La variable n'est lue que par _dev_unattended_label (lot 2) : on interprète
  # son étiquette plutôt que de relire la variable ici.
  option_label="$(_dev_unattended_label)"
  if [[ "$option_label" != allumée* ]]; then
    printf "Lancement refusé : l'option de chantier autonome est %s.\n" "$option_label" >&2
    printf "Condition : AI_CONTEXT_DEV_UNATTENDED=1, posée par celui qui lance la session (fiche workflow/aic-dev-chantier-autonome).\n" >&2
    printf "Rien n'a été créé.\n" >&2
    return 3
  fi

  batch_id="$(date +%F)-$slug"
  tracking_branch="aic/batch-$batch_id"
  cat <<EOF
## AIC Dev — lancement d'un chantier

MODE SANS VALIDATION HUMAINE ACTIF (AI_CONTEXT_DEV_UNATTENDED=1) : après ce lancement,
aucun accord n'est demandé jusqu'aux PR du chantier ; aucune PR n'est fusionnée.

- chantier : $batch_id
- branche de suivi : $tracking_branch

Conditions d'activation (fiche workflow/aic-dev-chantier-autonome), vérifiées avant toute création :
EOF

  # 0. yq v4 (mikefarah), obligatoire option allumée (décision 6 de la fiche) : il valide la
  # syntaxe des fichiers de lot (dev-batch.sh check-lot). Même test que dev-batch.sh (yq_v4) ;
  # le yq écrit en Python, d'une autre syntaxe, ne compte pas.
  yq_version="$(yq --version 2>&1 | sed -n 1p || true)"
  if yq_v4; then
    _dev_launch_ok "yq v4" "$yq_version"
  elif command -v yq >/dev/null 2>&1; then
    _dev_launch_refused "yq v4" "le yq du PATH n'est pas yq v4 (« ${yq_version:-version illisible} ») : installer yq v4 (https://github.com/mikefarah/yq), qui valide les fichiers de lot"
  else
    _dev_launch_refused "yq v4" "yq absent du PATH : installer yq v4 (https://github.com/mikefarah/yq), qui valide les fichiers de lot"
  fi

  # 1. Dépôt git avec branches et PR.
  provider="$(vcs_provider)"
  if [[ "$provider" == "git" ]] && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git_ok=1
    _dev_launch_ok "dépôt git" "branches et PR possibles"
  else
    _dev_launch_refused "dépôt git" "gestionnaire de versions « $provider » : un chantier exige git (branches et PR)"
  fi

  # 2. Branche d'intégration connue localement (aucun fetch).
  if [[ "$git_ok" -eq 1 ]]; then
    if [[ -z "$base" ]]; then
      base="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
      base="${base#origin/}"
      base="${base:-main}"
    fi
    if git check-ref-format --branch "$base" >/dev/null 2>&1 &&
       git rev-parse --verify --quiet "refs/remotes/origin/$base^{commit}" >/dev/null; then
      base_ref="origin/$base"
      _dev_launch_ok "branche d'intégration" "$base_ref"
    else
      _dev_launch_refused "branche d'intégration" "origin/$base inconnue de ce dépôt : lancer git fetch origin ou passer --base=<branche>"
    fi
  else
    _dev_launch_refused "branche d'intégration" "non vérifiable sans dépôt git"
  fi

  # 3. Non-régression vérifiable (précondition 8 de dev.md).
  if [[ -z "$base_ref" ]]; then
    _dev_launch_refused "non-régression" "non vérifiable sans branche d'intégration"
  elif [[ ! -f "$script_dir/check-baseline-regression.sh" ]]; then
    _dev_launch_refused "non-régression" "check-baseline-regression.sh introuvable"
  else
    baseline_out="$(bash "$script_dir/check-baseline-regression.sh" --plan --base="$base_ref" 2>/dev/null | sed -n 1p || true)"
    baseline_code="$(printf '%s\n' "$baseline_out" | sed -n 's/.* code=\([^ ]*\).*/\1/p')"
    baseline_reason="$(printf '%s\n' "$baseline_out" | sed -n 's/.*reason=\([^ ]*\).*/\1/p')"
    case "$baseline_out" in
      "BASELINE: planned"*) _dev_launch_ok "non-régression" "$baseline_out" ;;
      "BASELINE: skipped"*)
        if [[ "$baseline_code" == "absent" ]]; then
          _dev_launch_ok "non-régression" "dépôt documentaire, $baseline_out"
        elif [[ "$baseline_reason" == "quality.full_test_cmd-absent" ]]; then
          _dev_launch_refused "non-régression" "commande de suite complète absente (quality.full_test_cmd) dans un dépôt qui contient du code"
        else
          _dev_launch_refused "non-régression" "non vérifiable ($baseline_out)"
        fi ;;
      *) _dev_launch_refused "non-régression" "sortie illisible « ${baseline_out:-rien} »" ;;
    esac
  fi

  # 4. Au moins un agent disponible (précondition 5 de dev.md) : appel réel de la sonde.
  probe_rc=0
  probe_out="$(bash "$script_dir/aic-dev-probe.sh" --level=standard --root="$repo_root" 2>&1)" || probe_rc=$?
  if [[ "$probe_rc" -eq 0 ]]; then
    _dev_launch_ok "agent disponible" "$(grep -m1 '^AIC_DEV_PROBE: ok' <<<"$probe_out" || printf 'aic-dev-probe.sh --level=standard rend 0')"
  else
    _dev_launch_refused "agent disponible" "aic-dev-probe.sh --level=standard rend $probe_rc : $(grep -m1 '^AIC_DEV_PROBE:' <<<"$probe_out" || printf 'sortie sans ligne AIC_DEV_PROBE')"
  fi

  # 5. Ouverture de PR sans humain, et PR en brouillon (décision 27).
  pr_cmd="$(project_config_scalar delivery pr_create_cmd "" "$repo_root")"
  pr_draft="$(project_config_scalar delivery pr_draft "" "$repo_root")"
  if [[ -n "$pr_cmd" ]]; then
    _dev_launch_ok "commande d'ouverture de PR" "delivery.pr_create_cmd déclarée"
  else
    _dev_launch_refused "commande d'ouverture de PR" "delivery.pr_create_cmd absente : les PR du chantier s'ouvrent sans humain"
  fi
  if [[ "$pr_draft" == "true" ]]; then
    _dev_launch_ok "PR en brouillon" "delivery.pr_draft: true"
  else
    _dev_launch_refused "PR en brouillon" "delivery.pr_draft vaut « ${pr_draft:-absent} » : déclarer true seulement si delivery.pr_create_cmd ouvre une PR en brouillon quand AIC_PR_DRAFT=1"
  fi

  # 6. Chaque fiche : présente sur la branche d'intégration, phase spec ou
  # implement, contrôle strict vert, vérifiés sur une copie extraite de la base
  # (hors du dépôt, sans worktree ni branche).
  # Un échec de création ou d'extraction devient un refus nommé (code 4), et le
  # dossier temporaire, même partiellement rempli, est toujours supprimé.
  # Refus complété par l'étape en échec et son erreur (fiche
  # workflow/aic-dev-chantier-autonome, « Conditions d'activation »). Lecture et
  # extraction se suivent, sans tube, pour garder l'erreur de l'étape en échec ;
  # l'archive et le sous-dossier d'extraction (base_tree) sont deux entrées
  # distinctes du dossier temporaire, que la sortie supprime en entier.
  if [[ -n "$base_ref" ]]; then
    if base_copy_dir="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-launch.XXXXXX" 2>&1)" && [[ -d "$base_copy_dir" ]]; then
      trap 'rm -rf "$base_copy_dir"' EXIT
      base_tree="$base_copy_dir/copie"
      if ! base_copy_err="$(mkdir "$base_tree" 2>&1)"; then
        base_copy_cause="création du dossier (mktemp) en échec"
      elif ! base_copy_err="$(git archive --format=tar -o "$base_copy_dir/base.tar" "$base_ref" 2>&1)"; then
        base_copy_cause="lecture de la branche (git archive) en échec"
      elif ! base_copy_err="$(tar -xf "$base_copy_dir/base.tar" -C "$base_tree" 2>&1 </dev/null)"; then
        base_copy_cause="extraction (tar) en échec"
      else
        base_extracted=1
      fi
    else
      base_copy_cause="création du dossier (mktemp) en échec"
      base_copy_err="$base_copy_dir"
    fi
    base_copy_err="${base_copy_err%%$'\n'*}"
    base_copy_cause="$base_copy_cause : ${base_copy_err:0:200}"
  fi
  for feature in "${features[@]}"; do
    rel="$AI_CONTEXT_FEATURES_DIR/$feature.md"
    if [[ -z "$base_ref" ]]; then
      _dev_launch_refused "fiche $feature" "non vérifiable sans branche d'intégration"
    elif ! git cat-file -e "$base_ref:$rel" 2>/dev/null; then
      _dev_launch_refused "fiche $feature" "absente de $base_ref ($rel) : la fusionner avant le lancement"
    elif [[ "$base_extracted" -ne 1 ]]; then
      _dev_launch_refused "fiche $feature" "contrôle strict impossible : copie de $base_ref non créée dans le dossier temporaire (${TMPDIR:-/tmp}) : $base_copy_cause"
    elif [[ ! -f "$base_tree/.ai/scripts/check-feature-docs.sh" ]]; then
      _dev_launch_refused "fiche $feature" "contrôle strict impossible : copie de $base_ref sans .ai/scripts/check-feature-docs.sh"
    else
      phase="$(cd "$base_tree" && feature_frontmatter_scalar "$rel" progress.phase 2>/dev/null || true)"
      if [[ "$phase" != "spec" && "$phase" != "implement" ]]; then
        _dev_launch_refused "fiche $feature" "phase « ${phase:-illisible} » sur $base_ref : spec ou implement attendue"
      elif ! scopes_out="$(bash "$script_dir/dev-batch.sh" scopes "$base_tree/$rel" 2>&1)"; then
        _dev_launch_refused "fiche $feature" "annonce des périmètres invalide sur $base_ref (secondary_scopes) : $scopes_out"
      elif strict_out="$(cd "$base_tree" && bash .ai/scripts/check-feature-docs.sh --strict "$feature" 2>&1)"; then
        _dev_launch_ok "fiche $feature" "présente sur $base_ref, phase $phase, périmètres annoncés $(printf '%s\n' "$scopes_out" | paste -sd, - | sed 's/,/, /g'), contrôle strict vert"
      else
        _dev_launch_refused "fiche $feature" "contrôle strict en échec sur $base_ref (check-feature-docs.sh --strict $feature) : $(printf '%s\n' "$strict_out" | grep -v '^[[:space:]]*$' | tail -1)"
      fi
    fi
  done

  # 7. Nom court libre, quelle que soit la date : ni dossier de chantier, ni
  # branche de suivi, ni branche de lot (locales ou distantes déjà connues).
  # Une branche de lot aic/<scope>-<nom-court>-NN ne se distingue pas d'un scope
  # à tiret : le motif refuse large plutôt que d'accepter un nom pris.
  taken=""
  for ref in "$AI_CONTEXT_DOCS_ROOT"/batches/*; do
    [[ -d "$ref" && "${ref##*/}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-"$slug"$ ]] && taken="$taken dossier $ref ;"
  done
  if [[ -n "$base_ref" ]]; then
    while IFS= read -r ref; do
      [[ "${ref##*/}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-"$slug"$ ]] && taken="$taken dossier $ref sur $base_ref ;"
    done < <(git ls-tree -d --name-only "$base_ref" "$AI_CONTEXT_DOCS_ROOT/batches/" 2>/dev/null || true)
  fi
  if [[ "$git_ok" -eq 1 ]]; then
    while IFS= read -r ref; do
      if [[ "$ref" =~ ^refs/(heads|remotes/[^/]+)/aic/batch-[0-9]{4}-[0-9]{2}-[0-9]{2}-"$slug"$ ]]; then
        taken="$taken branche de suivi ${ref#refs/} ;"
      elif [[ "$ref" =~ ^refs/(heads|remotes/[^/]+)/aic/.+-"$slug"-[0-9]{2}$ ]]; then
        taken="$taken branche de lot ${ref#refs/} ;"
      fi
    done < <(git for-each-ref --format='%(refname)' refs/heads refs/remotes 2>/dev/null || true)
  fi
  if [[ -z "$taken" ]]; then
    _dev_launch_ok "nom court libre" "aucun dossier, branche de suivi ni branche de lot pour « $slug »"
  else
    _dev_launch_refused "nom court libre" "« $slug » déjà pris :${taken% ;}"
  fi

  echo
  if [[ "$failures" -gt 0 ]]; then
    printf "Lancement refusé : %s condition(s) non réunie(s), nommée(s) ci-dessus. Rien n'a été créé : ni dossier, ni branche, ni PR.\n" "$failures"
    printf "Contrat : « Conditions d'activation » de la fiche workflow/aic-dev-chantier-autonome.\n"
    return 4
  fi
  printf "Conditions réunies. Cette commande ne crée rien : la planification (aic-dev-plan) crée le dossier %s/batches/%s/, la branche %s et sa PR en brouillon.\n" "$AI_CONTEXT_DOCS_ROOT" "$batch_id" "$tracking_branch"
  return 0
)

run_repair_copier_metadata() {
  cd "$repo_root"
  local apply="no"
  local src_path="gh:qhuy/ai_context"
  local commit_ref="HEAD"
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --apply) apply="yes"; shift ;;
      --src-path) src_path="${2:?--src-path requiert une valeur}"; shift 2 ;;
      --commit|--vcs-ref) commit_ref="${2:?--commit requiert une valeur}"; shift 2 ;;
      -h|--help)
        echo "Usage: bash .ai/scripts/aic.sh repair-copier-metadata [--apply] [--src-path <src>] [--commit <ref>]"
        exit 0
        ;;
      *)
        echo "Argument inconnu: $1" >&2
        exit 2
        ;;
    esac
  done
  # Copier sous Windows ne lit pas `/c/depot`, la forme de Git Bash.
  case "${OSTYPE:-}:$src_path" in msys*:/*|cygwin*:/*) src_path="$(cygpath -m "$src_path")" ;; esac

  local answers_file="$repo_root/.copier-answers.yml"
  local status="absent"
  if [[ -f "$answers_file" ]]; then
    if grep -q '^_src_path:' "$answers_file" && grep -q '^_commit:' "$answers_file"; then
      status="complet"
    else
      status="incomplet"
    fi
  fi

  local tmp_answers
  _aic_mktemp_file tmp_answers copier-answers
  write_repaired_answers "$tmp_answers" "$src_path" "$commit_ref"

  cat <<EOF
## Copier Metadata Repair

État :
- .copier-answers.yml: $status
- src: $src_path
- commit/ref: $commit_ref
- apply: $apply

Metadata proposée :
\`\`\`yaml
EOF
  sed -n '1,120p' "$tmp_answers"
  cat <<'EOF'
```
EOF

  if [[ "$apply" == "yes" ]]; then
    if [[ "$status" == "complet" ]]; then
      echo
      echo "Aucune écriture : .copier-answers.yml contient déjà _src_path et _commit."
    else
      cp "$tmp_answers" "$answers_file"
      echo
      echo "Écrit : .copier-answers.yml"
    fi
  else
    cat <<'EOF'

Prochaine action minimale :
- Relire la metadata ci-dessus puis relancer avec `--apply` si elle correspond au scaffold réel.
- Ensuite tester sans downgrade : `copier update --vcs-ref=HEAD --dry-run` ou `bash .ai/scripts/aic.sh template-diff`.
EOF
  fi
  rm -f "$tmp_answers"
}

run_template_diff() {
  cd "$repo_root"
  local src_path="gh:qhuy/ai_context"
  local vcs_ref="HEAD"
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --src-path) src_path="${2:?--src-path requiert une valeur}"; shift 2 ;;
      --vcs-ref|--commit) vcs_ref="${2:?--vcs-ref requiert une valeur}"; shift 2 ;;
      -h|--help)
        echo "Usage: bash .ai/scripts/aic.sh template-diff [--src-path <src>] [--vcs-ref <ref>]"
        exit 0
        ;;
      *)
        echo "Argument inconnu: $1" >&2
        exit 2
        ;;
    esac
  done

  if ! command -v copier >/dev/null 2>&1; then
    echo "copier introuvable. Installer Copier puis relancer: pipx install copier" >&2
    exit 127
  fi

  local render_dir answers_tmp copy_log project_name docs_root scope_profile adoption_mode
  render_dir="$(mktemp -d "${TMPDIR:-/tmp}/ai-context-template-diff.XXXXXX")"
  _aic_mktemp_file answers_tmp template-data
  _aic_mktemp_file copy_log template-copy
  project_name="$(infer_project_name)"
  docs_root="$(infer_docs_root)"
  scope_profile="$(infer_scope_profile)"
  adoption_mode="$(infer_adoption_mode)"
  write_repaired_answers "$answers_tmp" "$src_path" "$vcs_ref"

  if ! copier copy --defaults --trust --vcs-ref="$vcs_ref" \
      --data project_name="$project_name" \
      --data docs_root="$docs_root" \
      --data scope_profile="$scope_profile" \
      --data adoption_mode="$adoption_mode" \
      --data modules="$(infer_modules)" \
      "$src_path" "$render_dir" >"$copy_log" 2>&1; then
    sed -n '1,120p' "$copy_log" >&2
    rm -rf "$render_dir" "$answers_tmp" "$copy_log"
    echo "Rendu template impossible depuis $src_path@$vcs_ref" >&2
    exit 1
  fi

  cat <<EOF
## Template Diff

Rendu externe :
- src: $src_path
- ref: $vcs_ref
- tmp: $render_dir
- repo courant modifié: non

Fichiers template différents ou absents :
EOF

  local found=0 rel
  local -a rendered=()
  # Lire d'abord, écrire ensuite (voir run_structural_checks) : une ligne ADD ou
  # CHANGE pouvait manquer alors que `found` restait posé.
  while IFS= read -r rel; do
    rendered+=("$rel")
  done < <(cd "$render_dir" && find . -type f | sed 's#^\./##' | sort)
  for rel in ${rendered[@]+"${rendered[@]}"}; do
    [[ "$rel" == ".copier-answers.yml" ]] && continue
    if [[ ! -e "$repo_root/$rel" ]]; then
      echo "- ADD $rel"
      found=1
    elif ! diff -q "$render_dir/$rel" "$repo_root/$rel" >/dev/null 2>&1; then
      echo "- CHANGE $rel"
      found=1
    fi
  done

  if [[ "$found" -eq 0 ]]; then
    echo "- Aucun écart détecté sur les fichiers rendus."
  fi

  cat <<EOF

Prochaine action minimale :
- Inspecter un fichier précis avec : diff -u "$repo_root/<path>" "$render_dir/<path>"
- Supprimer le rendu temporaire quand il n'est plus utile : rm -rf "$render_dir"
EOF

  rm -f "$answers_tmp" "$copy_log"
}

cmd="${1:-}"
case "$cmd" in
  ""|-h|--help|help)
    print_help
    exit 0
    ;;
esac
shift

case "$cmd" in
  init)       exec bash "$script_dir/aic-init.sh" "$@" ;;
  onboard)
    require_module procedures
    cat <<'EOF'
## AIC Onboard

`onboard` est un skill conversationnel, pas une commande CLI déterministe.

Utilise `aic-onboard` pour peupler, maintenir ou migrer l'overlay projet `.ai/project`
(registre de scopes). Modes init/sync/migrate auto-détectés ; écrit uniquement sous
`.ai/project/**`, après confirmation humaine.
EOF
    ;;
  frame|frame-bootstrap|frame-context) run_frame "$@" ;;
  pilot)
    require_module procedures
    cat <<'EOF'
## AIC Pilot

`pilot` est un skill conversationnel, pas une commande CLI déterministe.

Utilise `aic-pilot` pour un audit général, un backlog de constats ou un suivi transverse.
Le skill affiche la carte globale, traite un item actif à la fois et pose une seule question décisionnelle.
EOF
    ;;
  dev-plan)
    require_module procedures
    cat <<'EOF'
## AIC Dev Plan

`dev-plan` est un skill conversationnel, pas une commande CLI déterministe.

Utilise `aic-dev-plan` pour transformer une intention déjà cadrée en plan d'exécution
vérifiable : surfaces touchées, ordre des étapes, handoffs, contrats traversants et
checks par étape. Plan-only — aucun code, aucun commit.
EOF
    ;;
  dev)
    require_module lots
    case "${1:-}" in
      launch) shift; run_dev_launch "$@" ;;
      plan|check-plan|elements|check-lot|scopes|round|base|complement|relaunch|report|finish) exec bash "$script_dir/dev-batch.sh" "$@" ;;
      *) run_dev "$@" ;;
    esac ;;
  status)     run_status "$@" ;;
  diagnose)   run_diagnose "$@" ;;
  document-feature) run_document_feature "$@" ;;
  search)     exec bash "$script_dir/features-search.sh" "$@" ;;
  repair)     run_repair "$@" ;;
  repair-copier-metadata) run_repair_copier_metadata "$@" ;;
  template-diff) run_template_diff "$@" ;;
  ship)       run_ship "$@" ;;
  usage-claude) exec bash "$script_dir/usage-report.sh" "$@" ;;
  usage-codex) exec bash "$script_dir/codex-usage.sh" "$@" ;;
  knowledge)  require_module inter-depots; exec bash "$script_dir/knowledge.sh" "$@" ;;
  modules)    exec bash "$script_dir/modules.sh" "$@" ;;
  product-status) exec bash "$script_dir/product-status.sh" "$@" ;;
  product-portfolio) exec bash "$script_dir/product-portfolio.sh" "$@" ;;
  product-review) exec bash "$script_dir/product-review.sh" "$@" ;;
  doctor)     exec bash "$script_dir/doctor.sh" "$@" ;;
  resume)     exec bash "$script_dir/resume-features.sh" "$@" ;;
  audit)      exec bash "$script_dir/audit-features.sh" "$@" ;;
  migrate)
    case "${1:-}" in
      plan) shift; exec bash "$script_dir/migrate-all.sh" --plan "$@" ;;
      all) shift; exec bash "$script_dir/migrate-all.sh" "$@" ;;
      okf-type) shift; exec bash "$script_dir/migrate-okf-type.sh" "$@" ;;
      okf-indexes) shift; exec bash "$script_dir/migrate-okf-indexes.sh" "$@" ;;
      reference-accuracy) shift; exec bash "$script_dir/migrate-reference-accuracy.sh" "$@" ;;
      *)        exec bash "$script_dir/migrate-features.sh" "$@" ;;
    esac
    ;;
  pr-report)  exec bash "$script_dir/pr-report.sh" "$@" ;;
  review)     exec bash "$script_dir/review-delta.sh" "$@" ;;
  essai)      exec bash "$script_dir/essai.sh" "$@" ;;
  measure)    exec bash "$script_dir/measure-context-size.sh" "$@" ;;
  check)      exec bash "$script_dir/check-features.sh" "$@" ;;
  check-docs) exec bash "$script_dir/check-feature-docs.sh" "$@" ;;
  coverage)   exec bash "$script_dir/check-feature-coverage.sh" "$@" ;;
  shims)      exec bash "$script_dir/check-shims.sh" "$@" ;;
  index)      exec bash "$script_dir/build-feature-index.sh" "$@" ;;
  reminder)   exec bash "$script_dir/pre-turn-reminder.sh" "$@" ;;
  *)
    echo "Commande inconnue: $cmd" >&2
    print_help >&2
    exit 1
    ;;
esac
