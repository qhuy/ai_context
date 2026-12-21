#!/bin/bash
# test-knowledge-workflow.sh — workflow/knowledge-publish-search-link.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-workflow.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"

fail() {
  echo "✗ $*" >&2
  exit 1
}

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/core" "$tmp/hub"
for script in _lib.sh _vcs.sh _knowledge.sh check-knowledge.sh build-knowledge-index.sh knowledge.sh aic.sh build-feature-index.sh check-features.sh check-feature-coverage.sh check-product-links.sh check-shims.sh measure-context-size.sh review-delta.sh pr-report.sh; do
  cp "$repo_root/.ai/scripts/$script" "$tmp/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
cp "$repo_root/.ai/schema/knowledge.schema.json" "$tmp/.ai/schema/knowledge.schema.json"
cat > "$tmp/.ai/config.yml" <<'YAML'
docs_root: ".docs"
project_id: "knowledge-workflow-test"
YAML
cat > "$tmp/.ai/index.md" <<'MD'
# index
MD
cat > "$tmp/.ai/reminder.md" <<'MD'
# reminder
MD
cat > "$tmp/.docs/features/core/sample.md" <<'MD'
---
id: sample
scope: core
title: Sample
status: active
type: feature
depends_on: []
touches:
  - src/**
external_refs: {}
progress:
  phase: implement
  step: ""
  blockers: []
  resume_hint: ""
  updated: "2026-07-03"
---

# Sample
MD

(
  cd "$tmp"
  git init -q
  git config user.email "test@example.com"
  git config user.name "Test"
  git add .
  git commit -qm "chore: seed"
  rm -f .ai/.feature-index.json

  publish_fixture() {
    local fixture_hub="$1"
    local fixture_id="$2"
    local fixture_source="$3"
    local fixture_status="${4:-draft}"
    bash .ai/scripts/aic.sh knowledge publish \
      --hub "$fixture_hub" \
      --apply \
      --id "$fixture_id" \
      --type domain_knowledge \
      --title "Knowledge $fixture_id" \
      --summary "visibility-marker $fixture_status" \
      --source-project "$fixture_source" \
      --owner workflow-test \
      --confidence high \
      --sensitivity internal \
      --source-ref "$fixture_source:/source" \
      --usable-by workflow-test \
      --status "$fixture_status"
  }

  tree_state() {
    local root="$1"
    find "$root" -print | LC_ALL=C sort
    find "$root" -type f -exec shasum {} \; | LC_ALL=C sort
  }

  dry_run="$(bash .ai/scripts/aic.sh knowledge publish \
    --hub hub \
    --id legacy-billing-invoice-rules \
    --type domain_knowledge \
    --title "Regles de facturation legacy" \
    --summary "Regles de generation des factures dans le legacy ERP." \
    --source-project legacy-erp \
    --owner finance \
    --confidence high \
    --sensitivity internal \
    --source-ref "legacy-erp:/src/billing/InvoiceService.cs" \
    --usable-by migration-project)"
  grep -q "Mode: dry-run" <<<"$dry_run" || fail "publish dry-run n'affiche pas le mode"
  [[ ! -e hub/knowledge/legacy-erp/legacy-billing-invoice-rules.md ]] \
    || fail "publish dry-run a ecrit une fiche"

  bash .ai/scripts/aic.sh knowledge publish \
    --hub hub \
    --apply \
    --id legacy-billing-invoice-rules \
    --type domain_knowledge \
    --title "Regles de facturation legacy" \
    --summary "Regles de generation des factures dans le legacy ERP." \
    --source-project legacy-erp \
    --owner finance \
    --confidence high \
    --sensitivity internal \
    --source-ref "legacy-erp:/src/billing/InvoiceService.cs" \
    --source-ref "legacy-erp:.docs/features/core/invoice-module.md" \
    --usable-by migration-project >/dev/null

  [[ -f hub/knowledge/legacy-erp/legacy-billing-invoice-rules.md ]] \
    || fail "publish --apply n'a pas cree la fiche"
  [[ -f hub/index.json ]] || fail "publish --apply n'a pas regenere index.json"
  jq -e '.knowledge[0].uri == "knowledge://legacy-erp/legacy-billing-invoice-rules"' hub/index.json >/dev/null \
    || fail "index knowledge invalide"

  # Les identifiants sont refusés avant toute création de temporaire ou de chemin.
  hub_before="$(tree_state hub)"
  tmp_before="$(find "$TMPDIR" -mindepth 1 -maxdepth 1 -print | LC_ALL=C sort)"
  set +e
  invalid_id_out="$(publish_fixture hub ../../../outside-id safe-source 2>&1)"
  invalid_id_rc=$?
  set -e
  [[ "$invalid_id_rc" -ne 0 ]] || fail "publish accepte un id traversant"
  grep -q "id=.*kebab-case" <<<"$invalid_id_out" \
    || fail "publish ne nomme pas l'id kebab-case invalide"
  [[ ! -e "$tmp/outside-id.md" && ! -e "$TMPDIR/outside-id.md" ]] \
    || fail "un id traversant a ecrit hors du hub"
  [[ "$(tree_state hub)" == "$hub_before" ]] || fail "un id invalide a modifie le hub"
  [[ "$(find "$TMPDIR" -mindepth 1 -maxdepth 1 -print | LC_ALL=C sort)" == "$tmp_before" ]] \
    || fail "un id invalide a cree un temporaire"

  set +e
  invalid_source_out="$(publish_fixture hub safe-id ../../outside-source 2>&1)"
  invalid_source_rc=$?
  set -e
  [[ "$invalid_source_rc" -ne 0 ]] || fail "publish accepte un source_project traversant"
  grep -q "source_project=.*kebab-case" <<<"$invalid_source_out" \
    || fail "publish ne nomme pas le source_project kebab-case invalide"
  [[ ! -e "$tmp/outside-source" && ! -e "$TMPDIR/outside-source" ]] \
    || fail "un source_project traversant a ecrit hors du hub"
  [[ "$(tree_state hub)" == "$hub_before" ]] || fail "un source_project invalide a modifie le hub"
  [[ "$(find "$TMPDIR" -mindepth 1 -maxdepth 1 -print | LC_ALL=C sort)" == "$tmp_before" ]] \
    || fail "un source_project invalide a cree un temporaire"

  # Le hub lui-même peut être un lien : il est canonisé avant de construire les cibles.
  mkdir -p "$tmp/hub-physical"
  ln -s "$tmp/hub-physical" "$tmp/hub-link"
  publish_fixture "$tmp/hub-link" through-hub-link linked-project >/dev/null
  [[ -f "$tmp/hub-physical/knowledge/linked-project/through-hub-link.md" ]] \
    || fail "publish via un hub lie n'ecrit pas dans le hub canonique"
  [[ -f "$tmp/hub-physical/index.json" ]] || fail "publish via un hub lie n'indexe pas le hub canonique"

  # Politique sobre : tout lien symbolique sous les destinations mutables est refusé,
  # même interne au hub. Cela couvre aussi les liens externes et cassés.
  mkdir -p "$tmp/outside-knowledge" "$tmp/hub-knowledge-external"
  ln -s "$tmp/outside-knowledge" "$tmp/hub-knowledge-external/knowledge"
  set +e
  symlink_out="$(publish_fixture "$tmp/hub-knowledge-external" blocked external-project 2>&1)"
  symlink_rc=$?
  set -e
  [[ "$symlink_rc" -ne 0 ]] || fail "publish suit un lien knowledge/ externe"
  [[ -z "$(find "$tmp/outside-knowledge" -mindepth 1 -print -quit)" ]] \
    || fail "le lien knowledge/ externe a recu une fiche"
  [[ ! -e "$tmp/hub-knowledge-external/index.json" ]] \
    || fail "le refus du lien knowledge/ a cree un index"

  mkdir -p "$tmp/hub-knowledge-broken"
  ln -s "$tmp/missing-knowledge" "$tmp/hub-knowledge-broken/knowledge"
  set +e
  broken_out="$(publish_fixture "$tmp/hub-knowledge-broken" blocked broken-project 2>&1)"
  broken_rc=$?
  set -e
  [[ "$broken_rc" -ne 0 ]] || fail "publish accepte un lien knowledge/ casse"
  [[ ! -e "$tmp/hub-knowledge-broken/index.json" ]] \
    || fail "le refus du lien knowledge/ casse a cree un index"

  mkdir -p "$tmp/hub-knowledge-internal/storage"
  ln -s storage "$tmp/hub-knowledge-internal/knowledge"
  set +e
  internal_out="$(publish_fixture "$tmp/hub-knowledge-internal" blocked internal-project 2>&1)"
  internal_rc=$?
  set -e
  [[ "$internal_rc" -ne 0 ]] || fail "publish accepte un lien knowledge/ interne"
  [[ -z "$(find "$tmp/hub-knowledge-internal/storage" -mindepth 1 -print -quit)" ]] \
    || fail "le lien knowledge/ interne a recu une fiche"

  mkdir -p "$tmp/hub-source-link/knowledge" "$tmp/outside-source-link"
  ln -s "$tmp/outside-source-link" "$tmp/hub-source-link/knowledge/linked-source"
  set +e
  source_link_out="$(publish_fixture "$tmp/hub-source-link" blocked linked-source 2>&1)"
  source_link_rc=$?
  set -e
  [[ "$source_link_rc" -ne 0 ]] || fail "publish suit un dossier source lie"
  [[ -z "$(find "$tmp/outside-source-link" -mindepth 1 -print -quit)" ]] \
    || fail "le dossier source externe a recu une fiche"
  [[ ! -e "$tmp/hub-source-link/index.json" ]] || fail "le refus du dossier source a cree un index"

  mkdir -p "$tmp/hub-source-broken/knowledge"
  ln -s "$tmp/missing-source" "$tmp/hub-source-broken/knowledge/broken-source"
  set +e
  broken_source_out="$(publish_fixture "$tmp/hub-source-broken" blocked broken-source 2>&1)"
  broken_source_rc=$?
  set -e
  [[ "$broken_source_rc" -ne 0 ]] || fail "publish accepte un dossier source lie casse"
  [[ ! -e "$tmp/hub-source-broken/index.json" ]] \
    || fail "le refus du dossier source lie casse a cree un index"

  mkdir -p "$tmp/hub-target-link/knowledge/target-project" "$tmp/outside-target"
  printf 'sentinelle\n' > "$tmp/outside-target/blocked.md"
  ln -s "$tmp/outside-target/blocked.md" "$tmp/hub-target-link/knowledge/target-project/blocked.md"
  target_before="$(shasum "$tmp/outside-target/blocked.md")"
  set +e
  target_link_out="$(publish_fixture "$tmp/hub-target-link" blocked target-project 2>&1)"
  target_link_rc=$?
  set -e
  [[ "$target_link_rc" -ne 0 ]] || fail "publish accepte une fiche cible liee"
  [[ "$(shasum "$tmp/outside-target/blocked.md")" == "$target_before" ]] \
    || fail "publish a remplace la cible externe liee"
  [[ ! -e "$tmp/hub-target-link/index.json" ]] || fail "le refus de la cible liee a cree un index"

  mkdir -p "$tmp/hub-target-broken/knowledge/target-project"
  ln -s "$tmp/missing-target.md" "$tmp/hub-target-broken/knowledge/target-project/blocked.md"
  set +e
  broken_target_out="$(publish_fixture "$tmp/hub-target-broken" blocked target-project 2>&1)"
  broken_target_rc=$?
  set -e
  [[ "$broken_target_rc" -ne 0 ]] || fail "publish accepte une fiche cible liee cassee"
  [[ ! -e "$tmp/hub-target-broken/index.json" ]] \
    || fail "le refus de la cible liee cassee a cree un index"

  mkdir -p "$tmp/hub-target-directory/knowledge/target-project/blocked.md"
  set +e
  target_dir_out="$(publish_fixture "$tmp/hub-target-directory" blocked target-project 2>&1)"
  target_dir_rc=$?
  set -e
  [[ "$target_dir_rc" -ne 0 ]] || fail "publish accepte un dossier comme fiche cible"
  [[ -d "$tmp/hub-target-directory/knowledge/target-project/blocked.md" ]] \
    || fail "publish a remplace le dossier cible"
  [[ ! -e "$tmp/hub-target-directory/index.json" ]] || fail "le refus du dossier cible a cree un index"

  mkdir -p "$tmp/hub-index-link" "$tmp/outside-index-directory"
  ln -s "$tmp/outside-index-directory" "$tmp/hub-index-link/index.json"
  set +e
  index_link_out="$(publish_fixture "$tmp/hub-index-link" blocked index-project 2>&1)"
  index_link_rc=$?
  set -e
  [[ "$index_link_rc" -ne 0 ]] || fail "publish accepte index.json lie vers un dossier externe"
  [[ -z "$(find "$tmp/outside-index-directory" -mindepth 1 -print -quit)" ]] \
    || fail "publish a ecrit via index.json dans le dossier externe"
  [[ ! -e "$tmp/hub-index-link/knowledge/index-project/blocked.md" ]] \
    || fail "le refus d'index.json a laisse une fiche partielle"
  [[ -L "$tmp/hub-index-link/index.json" ]] || fail "le refus d'index.json a modifie le hub"

  mkdir -p "$tmp/hub-index-directory/index.json"
  set +e
  index_dir_out="$(publish_fixture "$tmp/hub-index-directory" blocked index-project 2>&1)"
  index_dir_rc=$?
  set -e
  [[ "$index_dir_rc" -ne 0 ]] || fail "publish accepte un dossier reel index.json"
  [[ -z "$(find "$tmp/hub-index-directory/index.json" -mindepth 1 -print -quit)" ]] \
    || fail "publish a ecrit dans le dossier index.json"
  [[ ! -e "$tmp/hub-index-directory/knowledge/index-project/blocked.md" ]] \
    || fail "le refus du dossier index.json a laisse une fiche partielle"

  search_out="$(bash .ai/scripts/aic.sh knowledge search --hub hub billing)"
  grep -q "knowledge://legacy-erp/legacy-billing-invoice-rules" <<<"$search_out" \
    || fail "search ne retrouve pas la connaissance"

  link_out="$(bash .ai/scripts/aic.sh knowledge link --hub hub --feature core/sample legacy-billing-invoice-rules)"
  grep -q "external_refs:" <<<"$link_out" || fail "link ne produit pas de snippet"
  grep -q "knowledge://legacy-erp/legacy-billing-invoice-rules" <<<"$link_out" \
    || fail "link ne contient pas l'URI canonique"

  import_out="$(bash .ai/scripts/aic.sh knowledge import --hub hub legacy-erp/legacy-billing-invoice-rules)"
  grep -q "Source: \`knowledge://legacy-erp/legacy-billing-invoice-rules\`" <<<"$import_out" \
    || fail "import ne cite pas la provenance"
  grep -q "Sensitivity: \`internal\`" <<<"$import_out" \
    || fail "import ne montre pas la sensibilite"
  grep -q "legacy-erp:/src/billing/InvoiceService.cs" <<<"$import_out" \
    || fail "import ne montre pas les source refs"

  freshness_out="$(bash .ai/scripts/aic.sh knowledge freshness --hub hub)"
  grep -q "checked_at=" <<<"$freshness_out" || fail "freshness ne montre pas checked_at"

  json_out="$(bash .ai/scripts/aic.sh knowledge search --hub hub --json legacy)"
  echo "$json_out" | jq -e 'length == 1 and .[0].owner == "finance"' >/dev/null \
    || fail "search --json invalide"

  # Une seconde publication valide doit reconstruire l'index avant le contrôle final.
  mkdir -p "$tmp/repeat-hub"
  publish_fixture "$tmp/repeat-hub" first-entry repeat-project >/dev/null
  publish_fixture "$tmp/repeat-hub" second-entry repeat-project >/dev/null
  jq -e '.knowledge | length == 2' "$tmp/repeat-hub/index.json" >/dev/null \
    || fail "deux publications successives ne produisent pas un index synchronise"

  publish_fixture hub draft-entry status-project draft >/dev/null
  publish_fixture hub published-entry status-project published >/dev/null
  publish_fixture hub deprecated-entry status-project deprecated >/dev/null
  publish_fixture hub retracted-entry status-project retracted >/dev/null

  visibility_out="$(bash .ai/scripts/aic.sh knowledge search --hub hub --json visibility-marker)"
  echo "$visibility_out" | jq -e '
    length == 3
    and ([.[].status] | sort) == ["deprecated", "draft", "published"]
    and all(.[]; .status != "retracted")
  ' >/dev/null || fail "search ne filtre pas seulement les connaissances retirees"
  [[ "$(echo "$visibility_out" | jq '[.[] | select(.id == "retracted-entry")] | length')" -eq 0 ]] \
    || fail "search propose encore une connaissance retiree"

  deprecated_link="$(bash .ai/scripts/aic.sh knowledge link --hub hub status-project/deprecated-entry)"
  grep -q 'knowledge://status-project/deprecated-entry' <<<"$deprecated_link" \
    || fail "link refuse une connaissance deprecated encore reutilisable"
  published_import="$(bash .ai/scripts/aic.sh knowledge import --hub hub published-entry)"
  grep -q 'knowledge://status-project/published-entry' <<<"$published_import" \
    || fail "import refuse une connaissance published"

  freshness_json="$(bash .ai/scripts/aic.sh knowledge freshness --hub hub --json)"
  echo "$freshness_json" | jq -e '
    [.[] | select(.uri | startswith("knowledge://status-project/"))] as $status_entries
    | ($status_entries | length) == 4
      and any($status_entries[]; .status == "retracted" and .uri == "knowledge://status-project/retracted-entry")
  ' >/dev/null || fail "freshness masque la connaissance retiree"

  set +e
  retracted_link_text="$(bash .ai/scripts/aic.sh knowledge link --hub hub retracted-entry 2>&1)"
  retracted_link_text_rc=$?
  set -e
  [[ "$retracted_link_text_rc" -ne 0 ]] || fail "link accepte l'alias d'une connaissance retiree"
  grep -q 'connaissance retiree.*knowledge://status-project/retracted-entry' <<<"$retracted_link_text" \
    || fail "link texte ne nomme pas explicitement la connaissance retiree"

  set +e
  retracted_import_text="$(bash .ai/scripts/aic.sh knowledge import --hub hub status-project/retracted-entry 2>&1)"
  retracted_import_text_rc=$?
  set -e
  [[ "$retracted_import_text_rc" -ne 0 ]] || fail "import accepte la reference d'une connaissance retiree"
  grep -q 'connaissance retiree.*knowledge://status-project/retracted-entry' <<<"$retracted_import_text" \
    || fail "import texte ne nomme pas explicitement la connaissance retiree"

  set +e
  bash .ai/scripts/aic.sh knowledge link --hub hub --json knowledge://status-project/retracted-entry \
    >"$tmp/retracted-link-json.stdout" 2>"$tmp/retracted-link-json.stderr"
  retracted_link_json_rc=$?
  set -e
  [[ "$retracted_link_json_rc" -ne 0 ]] || fail "link --json accepte l'URI d'une connaissance retiree"
  [[ ! -s "$tmp/retracted-link-json.stdout" ]] \
    || fail "link --json ecrit une erreur de retrait sur stdout"
  jq -e '
    .error == "knowledge_retracted"
    and .status == "retracted"
    and .uri == "knowledge://status-project/retracted-entry"
  ' "$tmp/retracted-link-json.stderr" >/dev/null \
    || fail "link --json ne rend pas l'erreur retiree explicite sur stderr"

  set +e
  bash .ai/scripts/aic.sh knowledge import --hub hub --json knowledge://status-project/retracted-entry \
    >"$tmp/retracted-import-json.stdout" 2>"$tmp/retracted-import-json.stderr"
  retracted_import_json_rc=$?
  set -e
  [[ "$retracted_import_json_rc" -ne 0 ]] || fail "import --json accepte l'URI d'une connaissance retiree"
  [[ ! -s "$tmp/retracted-import-json.stdout" ]] \
    || fail "import --json ecrit une erreur de retrait sur stdout"
  jq -e '
    .error == "knowledge_retracted"
    and .status == "retracted"
    and .uri == "knowledge://status-project/retracted-entry"
  ' "$tmp/retracted-import-json.stderr" >/dev/null \
    || fail "import --json ne rend pas l'erreur retiree explicite sur stderr"

  publish_fixture hub shared-id first-project draft >/dev/null
  publish_fixture hub shared-id second-project published >/dev/null
  set +e
  ambiguous_out="$(bash .ai/scripts/aic.sh knowledge link --hub hub shared-id 2>&1)"
  ambiguous_rc=$?
  set -e
  [[ "$ambiguous_rc" -ne 0 ]] || fail "link accepte encore une reference ambigue"
  grep -q "reference ambigue" <<<"$ambiguous_out" \
    || fail "le diagnostic de reference ambigue a change"

  set +e
  dup_out="$(bash .ai/scripts/aic.sh knowledge publish \
    --hub hub \
    --apply \
    --id legacy-billing-invoice-rules \
    --type domain_knowledge \
    --title "Regles de facturation legacy" \
    --summary "dup" \
    --source-project legacy-erp \
    --owner finance \
    --confidence high \
    --sensitivity internal \
    --source-ref "legacy-erp:/src/billing/InvoiceService.cs" \
    --usable-by migration-project 2>&1)"
  dup_rc=$?
  set -e
  [[ "$dup_rc" -ne 0 ]] || fail "publish duplicate aurait du echouer"
  grep -q "existe deja" <<<"$dup_out" || fail "message duplicate attendu absent"

  [[ ! -e .ai/.feature-index.json ]] || fail "aic knowledge a cree l'index feature"

  # --- check-links --gate : réglages de la barrière ---------------------------
  # Un lien vers une règle absente du hub ne bloque que si links_strict est vrai.
  # Une configuration présente mais illisible (ici un dossier à la place du
  # fichier) arrête le contrôle en nommant le réglage, jamais « non strict ».
  cat > .docs/features/core/lien-casse.md <<'MD'
---
id: lien-casse
scope: core
title: Lien cassé
status: active
type: feature
depends_on: []
touches:
  - lib/**
external_refs:
  knowledge: [knowledge://absent/regle-inconnue]
progress:
  phase: implement
  step: ""
  blockers: []
  resume_hint: ""
  updated: "2026-07-03"
---

# Lien cassé
MD
  gate_rc() {
    local rc=0
    bash .ai/scripts/knowledge.sh check-links --hub hub --gate >/dev/null 2>&1 || rc=$?
    printf '%s\n' "$rc"
  }
  set_project_config() {
    rm -rf .ai/project/config.yml
    mkdir -p .ai/project
    case "$1" in
      absent) ;;
      illisible) mkdir .ai/project/config.yml ;;
      *) printf '%s\n' "$1" > .ai/project/config.yml ;;
    esac
  }

  set_project_config $'knowledge:\n  links_strict: true'
  [[ "$(gate_rc)" -ne 0 ]] || fail "--gate : links_strict true lisible doit bloquer un lien cassé"
  set_project_config $'knowledge:\n  links_strict: false'
  [[ "$(gate_rc)" -eq 0 ]] || fail "--gate : links_strict false lisible doit rester informatif"
  set_project_config $'knowledge:\n  autre: x'
  [[ "$(gate_rc)" -eq 0 ]] || fail "--gate : clé absente doit garder le défaut non strict"
  set_project_config absent
  [[ "$(gate_rc)" -eq 0 ]] || fail "--gate : fichier absent doit garder le défaut non strict"

  set_project_config illisible
  # Chaque réglage illisible : code 1 exact et message qui le nomme. Les
  # réglages lus avant lui sont fixés par variable d'environnement.
  unreadable_rc() {
    local rc=0
    gate_out="$(env "$@" bash .ai/scripts/knowledge.sh check-links --hub hub --gate 2>&1)" || rc=$?
    unreadable_code="$rc"
  }
  unreadable_rc
  [[ "$unreadable_code" -eq 1 ]] \
    || fail "--gate : links_strict illisible doit rendre le code 1 (reçu $unreadable_code)"
  grep -q "knowledge.links_strict non lu" <<<"$gate_out" \
    || fail "--gate : l'erreur de lecture doit nommer knowledge.links_strict"
  json_err="$(bash .ai/scripts/knowledge.sh check-links --hub hub --gate --json 2>&1 >/dev/null)" || true
  grep -q '"error":"knowledge_setting_unreadable","setting":"knowledge.links_strict"' <<<"$json_err" \
    || fail "--gate --json : erreur structurée attendue pour knowledge.links_strict"
  unreadable_rc AI_CONTEXT_KNOWLEDGE_LINKS_STRICT=false
  [[ "$unreadable_code" -eq 1 ]] \
    || fail "--gate : copies_strict illisible doit rendre le code 1 (reçu $unreadable_code)"
  grep -q "knowledge.copies_strict non lu" <<<"$gate_out" \
    || fail "--gate : l'erreur de lecture doit nommer knowledge.copies_strict"
  unreadable_rc AI_CONTEXT_KNOWLEDGE_LINKS_STRICT=false AI_CONTEXT_KNOWLEDGE_COPIES_STRICT=false
  [[ "$unreadable_code" -eq 1 ]] \
    || fail "--gate : reviews_strict illisible doit rendre le code 1 (reçu $unreadable_code)"
  grep -q "knowledge.reviews_strict non lu" <<<"$gate_out" \
    || fail "--gate : l'erreur de lecture doit nommer knowledge.reviews_strict"
  # Trois variables définies : les fichiers ne sont pas lus pour ces réglages,
  # même illisibles ; la commande rend le verdict des liens (non strict ici).
  unreadable_rc AI_CONTEXT_KNOWLEDGE_LINKS_STRICT=false AI_CONTEXT_KNOWLEDGE_COPIES_STRICT=false \
    AI_CONTEXT_KNOWLEDGE_REVIEWS_STRICT=false
  [[ "$unreadable_code" -eq 0 ]] \
    || fail "--gate : trois variables définies, le fichier illisible ne doit pas être lu (reçu $unreadable_code)"
  ! grep -q "non lu" <<<"$gate_out" \
    || fail "--gate : trois variables définies, aucun réglage ne doit être signalé non lu"
  help_out="$(bash .ai/scripts/knowledge.sh check-links --help)"
  grep -q "Réglages de --gate : knowledge.links_strict, knowledge.copies_strict et knowledge.reviews_strict." <<<"$help_out" \
    || fail "check-links --help : les trois réglages de --gate doivent être nommés"
  grep -qF "Si la lecture d'un de ces réglages échoue (fichier de configuration présent mais illisible, et variable d'environnement du réglage non définie), --gate s'arrête en erreur, code 1." <<<"$help_out" \
    || fail "check-links --help : l'arrêt en code 1 sur lecture en échec doit être décrit"
  # L'aide ne résume plus --gate par le seul réglage des liens : l'aide générale
  # nomme les trois réglages et renvoie à l'aide de check-links, dont la ligne
  # --gate dit qu'elle parle des liens.
  general_help="$(bash .ai/scripts/knowledge.sh --help | tr '\n' ' ' | tr -s ' ')"
  grep -qF -- "--gate reads knowledge.links_strict, knowledge.copies_strict and knowledge.reviews_strict: see knowledge check-links --help" <<<"$general_help" \
    || fail "aide générale : --gate doit nommer les trois réglages et renvoyer à check-links --help"
  ! grep -qF "strict only when knowledge.links_strict" <<<"$general_help" \
    || fail "aide générale : --gate ne doit plus être résumé par links_strict seul"
  grep -qF -- "--gate : liens bloquants seulement si knowledge.links_strict vaut true (.ai/config.yml), sinon informatifs ; copies et relectures : voir --copies et --reviews." <<<"$help_out" \
    || fail "check-links --help : la ligne --gate doit dire qu'elle parle des liens"
  set_project_config absent
  rm -f .docs/features/core/lien-casse.md
)

echo "✅ test-knowledge-workflow PASS"
