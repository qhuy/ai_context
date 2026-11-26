#!/bin/bash
# test-knowledge-source-contract.sh — core/knowledge-source-contract.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-contract.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() {
  echo "✗ $*" >&2
  exit 1
}

mtime() {
  stat -c %Y "$1" 2>/dev/null || stat -f %m "$1"
}

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/hub/knowledge/legacy-erp"
for s in _lib.sh _vcs.sh _knowledge.sh check-knowledge.sh build-knowledge-index.sh; do
  cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
cp "$repo_root/.ai/schema/knowledge.schema.json" "$tmp/.ai/schema/knowledge.schema.json"

cat > "$tmp/hub/knowledge/legacy-erp/legacy-billing-invoice-rules.md" <<'MD'
---
id: legacy-billing-invoice-rules
type: domain_knowledge
title: "Regles de facturation legacy"
summary: "Regles de generation des factures dans le legacy ERP."
source_project: legacy-erp
owner: finance
confidence: high
freshness:
  status: verified
  checked_at: 2026-06-29
sensitivity: internal
source_refs:
  - legacy-erp:/src/billing/InvoiceService.cs
  - legacy-erp:.docs/features/core/invoice-module.md
usable_by:
  - migration-project
status: published
---

# Regles de facturation legacy
MD

(
  cd "$tmp"

  bash .ai/scripts/check-knowledge.sh hub >/dev/null \
    || fail "hub valide rejeté par check-knowledge"

  out="$(bash .ai/scripts/build-knowledge-index.sh hub)"
  printf '%s\n' "$out" | jq -e '
    .schema_version == "1"
    and (.knowledge | length) == 1
    and .knowledge[0].id == "legacy-billing-invoice-rules"
    and .knowledge[0].uri == "knowledge://legacy-erp/legacy-billing-invoice-rules"
    and .knowledge[0].freshness.status == "verified"
    and (.knowledge[0].source_refs | length) == 2
  ' >/dev/null || fail "index stdout invalide"
  [[ ! -f hub/index.json ]] || fail "stdout ne doit pas créer index.json"

  bash .ai/scripts/build-knowledge-index.sh --write hub >/dev/null
  [[ -f hub/index.json ]] || fail "--write n'a pas créé hub/index.json"
  before_mtime="$(mtime hub/index.json)"
  [[ "$before_mtime" =~ ^[0-9]+$ ]] || fail "mtime initial non numérique : $before_mtime"
  before_contract="$(jq -S 'del(.generated_at)' hub/index.json)"
  sleep 1
  bash .ai/scripts/build-knowledge-index.sh --write hub >/dev/null
  after_mtime="$(mtime hub/index.json)"
  [[ "$after_mtime" =~ ^[0-9]+$ ]] || fail "mtime final non numérique : $after_mtime"
  after_contract="$(jq -S 'del(.generated_at)' hub/index.json)"
  [[ "$before_mtime" == "$after_mtime" ]] || fail "--write a réécrit un index contractuellement identique"
  [[ "$before_contract" == "$after_contract" ]] || fail "contrat index instable hors generated_at"

  bash .ai/scripts/check-knowledge.sh hub >/dev/null \
    || fail "hub avec index synchronisé rejeté"

  # Le point d'entrée core refuse tout index non régulier avant génération :
  # aucun lien (interne, externe ou cassé) ni dossier ne doit être suivi,
  # remplacé ou peuplé. Tous les chemins restent confinés au tmp du test.
  mkdir -p guarded-hub outside
  printf 'cible externe intacte\n' > outside/external-index.json
  ln -s ../outside/external-index.json guarded-hub/index.json
  if bash .ai/scripts/build-knowledge-index.sh --write guarded-hub >/dev/null 2>&1; then
    fail "index symlink externe aurait dû être refusé"
  fi
  [[ "$(cat outside/external-index.json)" == "cible externe intacte" ]] \
    || fail "la cible externe du lien a été modifiée"

  rm guarded-hub/index.json
  printf 'cible interne intacte\n' > guarded-hub/real-index.json
  ln -s real-index.json guarded-hub/index.json
  if bash .ai/scripts/build-knowledge-index.sh --write guarded-hub >/dev/null 2>&1; then
    fail "index symlink interne aurait dû être refusé"
  fi
  [[ "$(cat guarded-hub/real-index.json)" == "cible interne intacte" ]] \
    || fail "la cible interne du lien a été modifiée"

  rm guarded-hub/index.json
  ln -s ../outside/missing-index.json guarded-hub/index.json
  if bash .ai/scripts/build-knowledge-index.sh --write guarded-hub >/dev/null 2>&1; then
    fail "index symlink cassé aurait dû être refusé"
  fi
  [[ ! -e outside/missing-index.json ]] \
    || fail "la cible absente du lien cassé a été créée"

  rm guarded-hub/index.json
  mkdir guarded-hub/index.json
  printf 'marqueur intact\n' > guarded-hub/index.json/marker
  if bash .ai/scripts/build-knowledge-index.sh --write guarded-hub >/dev/null 2>&1; then
    fail "index réel dossier aurait dû être refusé"
  fi
  [[ "$(cat guarded-hub/index.json/marker)" == "marqueur intact" ]] \
    || fail "le dossier index existant a été modifié"

  # Le hub racine peut lui-même être un lien : seule la destination index.json
  # est contrainte. Un index régulier identique conserve toujours sa mtime.
  ln -s hub hub-link
  before_mtime="$(mtime hub/index.json)"
  bash .ai/scripts/build-knowledge-index.sh --write hub-link >/dev/null \
    || fail "hub racine symlink valide rejeté"
  [[ "$before_mtime" == "$(mtime hub/index.json)" ]] \
    || fail "hub symlink a réécrit un index régulier inchangé"

  mkdir -p invalid/knowledge/legacy-erp invalid/knowledge/product-crm
  cp hub/knowledge/legacy-erp/legacy-billing-invoice-rules.md invalid/knowledge/product-crm/legacy-billing-invoice-rules.md
  set +e
  invalid_out="$(bash .ai/scripts/check-knowledge.sh invalid 2>&1)"
  invalid_rc=$?
  set -e
  [[ "$invalid_rc" -ne 0 ]] || fail "source_project incohérent aurait dû échouer"
  echo "$invalid_out" | grep -q "dossier source 'product-crm' different de source_project='legacy-erp'" \
    || { echo "$invalid_out"; fail "message source_project attendu absent"; }

  cp hub/knowledge/legacy-erp/legacy-billing-invoice-rules.md invalid/knowledge/legacy-erp/missing-owner.md
  perl -0pi -e 's/id: legacy-billing-invoice-rules/id: missing-owner/; s/owner: finance\n//' invalid/knowledge/legacy-erp/missing-owner.md
  set +e
  missing_out="$(bash .ai/scripts/check-knowledge.sh invalid 2>&1)"
  missing_rc=$?
  set -e
  [[ "$missing_rc" -ne 0 ]] || fail "owner manquant aurait dû échouer"
  echo "$missing_out" | grep -q "champ obligatoire 'owner' manquant" \
    || { echo "$missing_out"; fail "message owner manquant attendu absent"; }

  # Champs optionnels portés par l'index : freshness.evidence et canonical_ref,
  # présents seulement quand la fiche les renseigne (valeur brute).
  mkdir -p optional/knowledge/legacy-erp
  cp hub/knowledge/legacy-erp/legacy-billing-invoice-rules.md optional/knowledge/legacy-erp/
  perl -pe 's/^id: .*/id: invoice-copy/;
    s/^  checked_at: .*/  checked_at: 2026-06-29\n  evidence: "Revue finance, PR #12" # commentaire/;
    s#^status: published#status: published\ncanonical_ref: legacy-erp/legacy-billing-invoice-rules#' \
    hub/knowledge/legacy-erp/legacy-billing-invoice-rules.md > optional/knowledge/legacy-erp/invoice-copy.md
  opt_index="$(bash .ai/scripts/build-knowledge-index.sh optional)"
  printf '%s\n' "$opt_index" | jq -e '
    (.knowledge | map({(.id): .}) | add) as $k
    | $k["invoice-copy"].freshness.evidence == "Revue finance, PR #12"
      and $k["invoice-copy"].canonical_ref == "legacy-erp/legacy-billing-invoice-rules"
      and ($k["legacy-billing-invoice-rules"].freshness | has("evidence") | not)
      and ($k["legacy-billing-invoice-rules"] | has("canonical_ref") | not)
  ' >/dev/null || { echo "$opt_index"; fail "index : evidence/canonical_ref absents ou mal reportés"; }

  # Échappements YAML entre guillemets : apostrophe doublée et guillemet échappé
  # ne ferment pas la valeur ; « # » qui suit reste dans la preuve, comme yq.
  mkdir -p quoted/knowledge/legacy-erp
  n=0
  for ev in "'L''audit #123'" '"preuve \"CRM\" #412" # c' "'L''audit #7' # c" '"a\\b #9"'; do
    n=$((n + 1))
    EV="$ev" N="$n" perl -pe 's/^id: .*/id: q$ENV{N}/;
      s/^  checked_at: .*/  checked_at: 2026-06-29\n  evidence: $ENV{EV}/;
      s/^title: .*/title: $ENV{EV}/' \
      hub/knowledge/legacy-erp/legacy-billing-invoice-rules.md > "quoted/knowledge/legacy-erp/q$n.md"
  done
  expected=("L'audit #123" 'preuve "CRM" #412' "L'audit #7" 'a\b #9')
  q_index="$(bash .ai/scripts/build-knowledge-index.sh quoted)"
  (
    # shellcheck source=/dev/null
    . .ai/scripts/_lib.sh
    # shellcheck source=/dev/null
    . .ai/scripts/_knowledge.sh
    stream="$(mktemp "${TMPDIR:-/tmp}/aic-kr-stream.XXXXXX")"
    knowledge_find_files quoted | knowledge_extract_records "$stream" > quoted-records.txt
    rm -f "$stream"
    while IFS= read -r line; do
      knowledge_split_record "$line"
      f="${KR[$KR_FILE]}"; i="$(basename "$f" .md)"; i="${i#q}"
      want="${expected[$((i - 1))]}"
      [[ "${KR[$KR_EVIDENCE]}" == "$want" ]] || fail "$f : preuve lue en une passe '${KR[$KR_EVIDENCE]}' au lieu de '$want'"
      [[ "${KR[$KR_TITLE]}" == "$want" ]] || fail "$f : titre lu en une passe '${KR[$KR_TITLE]}' au lieu de '$want'"
      [[ "$(knowledge_fm_nested_scalar "$f" freshness evidence)" == "$want" ]] || fail "$f : preuve mal lue par le lecteur historique"
      [[ "$(knowledge_fm_scalar "$f" title)" == "$want" ]] || fail "$f : titre mal lu par le lecteur historique"
      [[ "$(printf '%s\n' "$q_index" | jq -r --arg id "q$i" '.knowledge[] | select(.id == $id) | .freshness.evidence')" == "$want" ]] \
        || fail "$f : preuve mal reportée dans l'index"
      if command -v yq >/dev/null 2>&1; then
        [[ "$(knowledge_frontmatter "$f" | yq -r '.freshness.evidence')" == "$want" ]] || fail "$f : attente divergente de yq"
      fi
    done < quoted-records.txt
    [[ "$(wc -l < quoted-records.txt | tr -d ' ')" == 4 ]] || fail "valeurs échappées : quatre fiches attendues"
  ) || exit 1

  # La lecture en une passe rend exactement ce que rendent les lecteurs fiche par
  # fiche (knowledge_frontmatter, knowledge_fm_scalar, _nested_scalar, _list).
  mkdir -p tricky/knowledge/p
  printf -- '---\nid: "a"  # c\ntitle: '\''x'\'' # y\nsummary:   spaced   \nfreshness:\n\n  status: verified\n    evidence: profond\n  evidence: "e # garde" # c\n# col0\n  checked_at: 2026-01-01\ncanonical_ref: p/b\nsource_refs: [ "a" , '\''b'\'', c#x ]\nusable_by:\n  # note\n  -\n  - []\n  - "q" \n  - x # garde\n   - z\nstatus: draft\nstatus: published\n---\nid: fuite\n' > tricky/knowledge/p/a.md
  printf -- '---\nfreshness: {checked_at: 2026-01-01}\nsource_refs: []\nusable_by:\n- u\nother: 1\n- hors-liste\n---\n' > tricky/knowledge/p/b.md
  printf -- '---\n\n\n---\n' > tricky/knowledge/p/c.md
  printf 'id: sans-frontmatter\n' > tricky/knowledge/p/d.md
  : > tricky/knowledge/p/e.md
  printf -- '---\nid: une-seule-barriere\n' > tricky/knowledge/p/f.md
  (
    # shellcheck source=/dev/null
    . .ai/scripts/_lib.sh
    # shellcheck source=/dev/null
    . .ai/scripts/_knowledge.sh
    stream="$(mktemp "${TMPDIR:-/tmp}/aic-kr-stream.XXXXXX")"
    knowledge_find_files tricky | knowledge_extract_records "$stream" > records.txt
    rm -f "$stream"
    [[ "$(wc -l < records.txt | tr -d ' ')" == 6 ]] || fail "lecture en une passe : un enregistrement par fiche attendu"
    while IFS= read -r line; do
      knowledge_split_record "$line"
      f="${KR[$KR_FILE]}"
      [[ "${KR[18]}" == "." ]] || fail "$f : sentinelle d'enregistrement absente"
      expect_fm=0; [[ -n "$(knowledge_frontmatter "$f")" ]] && expect_fm=1
      [[ "${KR[$KR_HAS_FM]}" == "$expect_fm" ]] || fail "$f : présence du frontmatter divergente"
      for pair in id:$KR_ID type:$KR_TYPE title:$KR_TITLE summary:$KR_SUMMARY source_project:$KR_SOURCE_PROJECT \
        owner:$KR_OWNER confidence:$KR_CONFIDENCE sensitivity:$KR_SENSITIVITY status:$KR_STATUS canonical_ref:$KR_CANONICAL_REF; do
        [[ "${KR[${pair#*:}]}" == "$(knowledge_fm_scalar "$f" "${pair%%:*}")" ]] \
          || fail "$f : champ ${pair%%:*} divergent ('${KR[${pair#*:}]}')"
      done
      for pair in checked_at:$KR_CHECKED_AT status:$KR_FRESHNESS_STATUS evidence:$KR_EVIDENCE; do
        [[ "${KR[${pair#*:}]}" == "$(knowledge_fm_nested_scalar "$f" freshness "${pair%%:*}")" ]] \
          || fail "$f : champ freshness.${pair%%:*} divergent ('${KR[${pair#*:}]}')"
      done
      for pair in source_refs:$KR_SOURCE_REFS usable_by:$KR_USABLE_BY; do
        [[ "$(printf '%s' "${KR[${pair#*:}]}" | tr '\036' '\n')" == "$(knowledge_fm_list "$f" "${pair%%:*}")" ]] \
          || fail "$f : liste ${pair%%:*} divergente"
      done
    done < records.txt
  ) || exit 1

  # Vérification YAML groupée : un frontmatter fait de commentaires (aucune
  # ligne rendue par le flux) ou une fiche vérifiée seule (« ... ») gardent le
  # verdict de la vérification fiche par fiche.
  if command -v yq >/dev/null 2>&1; then
    mkdir -p yamlmix/knowledge/legacy-erp
    for n in r1 r2 r3; do
      sed "s/^id: .*/id: $n/" hub/knowledge/legacy-erp/legacy-billing-invoice-rules.md > "yamlmix/knowledge/legacy-erp/$n.md"
    done
    perl -0pi -e 's/status: published\n---/status: published\n...\n---/' yamlmix/knowledge/legacy-erp/r2.md
    printf -- '---\n# seulement un commentaire\n---\n' > yamlmix/knowledge/legacy-erp/r0.md
    set +e
    mix_out="$(bash .ai/scripts/check-knowledge.sh yamlmix 2>&1)"
    mix_rc=$?
    set -e
    [[ "$mix_rc" -ne 0 ]] || fail "frontmatter de commentaires aurait dû échouer"
    echo "$mix_out" | grep -q "r0.md : frontmatter YAML invalide" || { echo "$mix_out"; fail "r0 : YAML invalide attendu"; }
    for n in r1 r2 r3; do
      echo "$mix_out" | grep -q "✓ knowledge/legacy-erp/$n.md" || { echo "$mix_out"; fail "$n devrait rester valide"; }
    done
    # Sans frontmatter de commentaires, le flux groupé sert : la fiche vérifiée
    # seule (r2) ne doit pas décaler le verdict de la suivante (r3, « false »).
    rm yamlmix/knowledge/legacy-erp/r0.md
    printf -- '---\nfalse\n---\n' > yamlmix/knowledge/legacy-erp/r3.md
    set +e
    mix_out="$(bash .ai/scripts/check-knowledge.sh yamlmix 2>&1)"
    set -e
    echo "$mix_out" | grep -q "r3.md : frontmatter YAML invalide" || { echo "$mix_out"; fail "r3 : YAML invalide attendu"; }
    for n in r1 r2; do
      echo "$mix_out" | grep -q "✓ knowledge/legacy-erp/$n.md" || { echo "$mix_out"; fail "$n devrait rester valide"; }
    done
  fi

  mkdir -p empty
  bash .ai/scripts/check-knowledge.sh empty >/dev/null \
    || fail "hub vide devrait passer"
  empty_index="$(bash .ai/scripts/build-knowledge-index.sh empty)"
  printf '%s\n' "$empty_index" | jq -e '.knowledge == []' >/dev/null \
    || fail "index hub vide invalide"
)

echo "✅ test-knowledge-source-contract PASS"
