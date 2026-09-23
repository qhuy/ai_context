#!/bin/bash
# test-auto-worklog-flush.sh — workflow/auto-worklog (fix churn date).
#
# Le flush Stop append au worklog la trace des éditions MAIS ne bumpe PLUS
# progress.updated dans le frontmatter (sinon "commits juste pour la date").

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-auto-worklog-flush.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/core" "$tmp/src"
for s in _lib.sh build-feature-index.sh auto-worklog-flush.sh auto-worklog-log.sh; do
  cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"

cat > "$tmp/.ai/config.yml" <<'YAML'
docs_root: ".docs"
project_id: "auto-worklog-flush-test"
YAML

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
progress:
  phase: implement
  step: ""
  blockers: []
  resume_hint: ""
  updated: "2026-01-01"
---
# Sample
MD

printf 'export const x = 1;\n' > "$tmp/src/app.ts"

cd "$tmp"
bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1
# Trace d'un édit structurel de src/app.ts pour core/sample (comme PostToolUse).
printf '{"feature":"core/sample","file":"src/app.ts","ts":"2026-06-26T00:00:00Z"}\n' > .ai/.session-edits.log

bash .ai/scripts/auto-worklog-flush.sh

# 1. Worklog appendé avec le fichier édité.
[[ -f .docs/features/core/sample.worklog.md ]] || fail "worklog non créé par le flush"
grep -q 'src/app.ts' .docs/features/core/sample.worklog.md || fail "le worklog devrait lister le fichier édité"

# 2. RÉGRESSION fix churn : progress.updated NON modifié par le flush.
grep -q 'updated: "2026-01-01"' .docs/features/core/sample.md \
  || fail "le flush ne doit PAS bumper progress.updated (churn date)"

# 3. Le log de session est consommé (déplacé vers .flushed).
[[ ! -s .ai/.session-edits.log ]] || fail "le log de session aurait dû être vidé/déplacé"

# ── Anti-churn : pas de bloc auto si la feature est documentée manuellement ce tour ──

# 4. auto-worklog-log.sh marque une feature dont la DOC (fiche/worklog) est éditée.
rm -f .ai/.session-docs.log
printf '{"tool_name":"Edit","tool_input":{"file_path":".docs/features/core/sample.worklog.md"}}' \
  | bash .ai/scripts/auto-worklog-log.sh
grep -qx 'core/sample' .ai/.session-docs.log 2>/dev/null \
  || fail "auto-worklog-log devrait marquer core/sample (édit doc) dans .session-docs.log"

# 5. Le flush NE ré-append PAS de bloc auto pour une feature documentée ce tour.
blocks_before=$(grep -c '^## .* — auto$' .docs/features/core/sample.worklog.md)
printf '{"feature":"core/sample","file":"src/app2.ts","ts":"2026-06-26T00:00:00Z"}\n' > .ai/.session-edits.log
printf 'core/sample\n' > .ai/.session-docs.log
bash .ai/scripts/auto-worklog-flush.sh
blocks_after=$(grep -c '^## .* — auto$' .docs/features/core/sample.worklog.md)
[[ "$blocks_after" -eq "$blocks_before" ]] \
  || fail "le flush ne doit PAS ajouter de bloc auto pour une feature documentée ce tour"
grep -q 'src/app2.ts' .docs/features/core/sample.worklog.md \
  && fail "src/app2.ts ne doit PAS apparaître (feature documentée → bloc auto supprimé)" || true

# 6. Le marqueur .session-docs.log est nettoyé après le flush.
[[ ! -f .ai/.session-docs.log ]] || fail ".session-docs.log devrait être nettoyé par le flush"

# 7. Contrôle : une feature NON documentée reçoit toujours son bloc auto (filet de sécurité).
printf '{"feature":"core/sample","file":"src/app3.ts","ts":"2026-06-26T00:00:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
grep -q 'src/app3.ts' .docs/features/core/sample.worklog.md \
  || fail "une feature non documentée doit toujours recevoir son bloc auto (filet de sécurité)"

# ── Worklog scellé (status hors draft/active) : le flush ne journalise jamais ──

# 8. Feature status: done — aucun worklog créé pour elle ; core/sample (active) reçoit
#    quand même son bloc dans le même flush (garde sélective par feature).
mkdir -p lib
printf 'export const y = 1;\n' > lib/x.ts
cat > .docs/features/core/sealed.md <<'MD'
---
id: sealed
scope: core
title: Sealed
status: done
type: feature
depends_on: []
touches:
  - lib/**
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: ""
  updated: "2026-01-01"
---
# Sealed
MD
bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1
{
  printf '{"feature":"core/sealed","file":"lib/x.ts","ts":"2026-09-22T00:00:00Z"}\n'
  printf '{"feature":"core/sample","file":"src/app4.ts","ts":"2026-09-22T00:00:00Z"}\n'
} > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
[[ ! -f .docs/features/core/sealed.worklog.md ]] \
  || fail "une feature status:done ne doit recevoir aucun worklog du flush (worklog scellé)"
grep -q 'src/app4.ts' .docs/features/core/sample.worklog.md \
  || fail "core/sample (active) doit toujours recevoir son bloc auto malgré la garde de scellement"

# 9. Même garde avec status: archived.
sed -i.bak 's/^status: done$/status: archived/' .docs/features/core/sealed.md
rm -f .docs/features/core/sealed.md.bak
bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1
printf '{"feature":"core/sealed","file":"lib/x.ts","ts":"2026-09-22T00:01:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
[[ ! -f .docs/features/core/sealed.worklog.md ]] \
  || fail "une feature status:archived ne doit recevoir aucun worklog du flush (worklog scellé)"

# ── Source de vérité du statut : la fiche prime sur l'index périmé (D-H3) ──

# 10. Index construit avec status: active, PUIS fiche passée à status: done SANS
#     rebuild → le flush lit le statut dans la fiche (scellé) : aucun worklog.
mkdir -p svc
printf 'export const z = 1;\n' > svc/y.ts
cat > .docs/features/core/stale.md <<'MD'
---
id: stale
scope: core
title: Stale
status: active
type: feature
depends_on: []
touches:
  - svc/**
progress:
  phase: implement
  step: ""
  blockers: []
  resume_hint: ""
  updated: "2026-01-01"
---
# Stale
MD
bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1
sed -i.bak 's/^status: active$/status: done/' .docs/features/core/stale.md
rm -f .docs/features/core/stale.md.bak
printf '{"feature":"core/stale","file":"svc/y.ts","ts":"2026-09-22T00:02:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
[[ ! -f .docs/features/core/stale.worklog.md ]] \
  || fail "la fiche (status:done) doit primer sur l'index resté active : aucun worklog attendu"

# 11. Inverse : la fiche est repassée active SANS rebuild (l'index reste "done",
#     hérité du rebuild automatique en fin de flush du cas 10 ci-dessus) → le
#     flush lit le statut dans la fiche (active) et journalise malgré l'index périmé.
sed -i.bak 's/^status: done$/status: active/' .docs/features/core/stale.md
rm -f .docs/features/core/stale.md.bak
printf '{"feature":"core/stale","file":"svc/y.ts","ts":"2026-09-22T00:03:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
grep -q 'svc/y.ts' .docs/features/core/stale.worklog.md \
  || fail "la fiche (status:active) doit primer sur l'index resté done : le bloc doit être écrit"

# 12. Statut mal formé (`"active # TODO"`), fiche PRÉSENTE dans l'index (rebuild fait avec
#     `status: active`, puis statut rendu invalide SANS rebuild) : la garde est réellement
#     traversée ; hors énumération ⇒ scellé, aucun worklog (revues adverses n°4 et n°5).
mkdir -p bad
printf 'export const z = 1;\n' > bad/y.ts
cat > .docs/features/core/malformed.md <<'MD'
---
id: malformed
scope: core
title: Malformed
status: active
type: feature
depends_on: []
touches:
  - bad/**
progress:
  phase: implement
  step: ""
  blockers: []
  resume_hint: ""
  updated: "2026-01-01"
---
# Malformed
MD
bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1
jq -e '.features[] | select(.scope=="core" and .id=="malformed")' .ai/.feature-index.json >/dev/null 2>&1 \
  || fail "précondition : core/malformed doit être dans l'index avant le flush"
sed -i.bak 's/^status: active$/status: "active # TODO"/' .docs/features/core/malformed.md
rm -f .docs/features/core/malformed.md.bak
grep -q '^status: "active # TODO"$' .docs/features/core/malformed.md || fail "précondition : statut mal formé non écrit"
printf '{"feature":"core/malformed","file":"bad/y.ts","ts":"2026-09-22T00:02:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
[[ ! -f .docs/features/core/malformed.worklog.md ]] \
  || fail "un statut mal formé (\"active # TODO\") doit être traité comme scellé : aucun worklog"

# 13. Même fiche indexée, statut `"active" junk` (guillemets suivis de bruit) : brut, scellé.
sed -i.bak 's/^status: "active # TODO"$/status: "active" junk/' .docs/features/core/malformed.md
rm -f .docs/features/core/malformed.md.bak
printf '{"feature":"core/malformed","file":"bad/y.ts","ts":"2026-09-22T00:03:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
[[ ! -f .docs/features/core/malformed.worklog.md ]] \
  || fail "un statut \"active\" junk doit rester brut et être traité comme scellé : aucun worklog"


# Remet core/malformed en YAML valide `active`, reconstruit l'index et vérifie sa présence :
# chaque cas 14-16 doit être RÉSOLU dans l'index (donc traverser la garde) avant la mutation
# faite sans rebuild (revue adverse n°9 : le flush du cas 13 avait exclu la fiche au YAML invalide).
reindex_malformed_active() {
  # Régénère la fiche canonique complète (les cas précédents peuvent l'avoir rendue
  # sans frontmatter ou non canonique : un simple `sed` n'aurait plus rien à remplacer).
  cat > .docs/features/core/malformed.md <<'MD'
---
id: malformed
scope: core
title: Malformed
status: active
type: feature
depends_on: []
touches:
  - bad/**
progress:
  phase: implement
  step: ""
  blockers: []
  resume_hint: ""
  updated: "2026-01-01"
---
# Malformed
MD
  bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1
  jq -e '.features[] | select(.scope=="core" and .id=="malformed" and .status=="active")' .ai/.feature-index.json >/dev/null 2>&1 \
    || { echo "--- index (malformed) : $(jq -c '.features[] | select(.id=="malformed") | {status, path}' .ai/.feature-index.json 2>/dev/null)" >&2; echo "--- frontmatter :" >&2; sed -n '1,8p' .docs/features/core/malformed.md >&2; fail "précondition : core/malformed doit être dans l'index en active avant la mutation"; }
}

# 14. Clé présente mais vide (`status: ""`), index encore `active` : pas de repli index,
#     hors énumération ⇒ scellé (revue adverse n°6).
reindex_malformed_active
sed -i.bak 's/^status: .*$/status: ""/' .docs/features/core/malformed.md
rm -f .docs/features/core/malformed.md.bak
grep -q '^status: ""$' .docs/features/core/malformed.md || fail "précondition : status vide non écrit"
printf '{"feature":"core/malformed","file":"bad/y.ts","ts":"2026-09-22T00:04:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
[[ ! -f .docs/features/core/malformed.worklog.md ]] \
  || fail "status: \"\" (clé présente, valeur vide) doit être traité comme scellé : aucun worklog"

# 15. Clé nue `status:` : même règle.
reindex_malformed_active
sed -i.bak 's/^status: .*$/status:/' .docs/features/core/malformed.md
rm -f .docs/features/core/malformed.md.bak
printf '{"feature":"core/malformed","file":"bad/y.ts","ts":"2026-09-22T00:05:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
[[ ! -f .docs/features/core/malformed.worklog.md ]] \
  || fail "status: nu (clé présente, valeur vide) doit être traité comme scellé : aucun worklog"

# 16. Clé `status` dupliquée (`active` puis `done`) sur la fiche indexée `active` : l'index (yq)
#     lirait `done`, un grep naïf `active` ; la capacité rend l'état 3 (dupliquée) ⇒ scellé (revue n°8).
reindex_malformed_active
sed -i.bak 's/^title: Malformed$/title: Malformed\
status: done/' .docs/features/core/malformed.md
rm -f .docs/features/core/malformed.md.bak
[[ "$(grep -c '^status:' .docs/features/core/malformed.md)" -eq 2 ]] || fail "précondition : deux clés status attendues"
printf '{"feature":"core/malformed","file":"bad/y.ts","ts":"2026-09-22T00:06:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
[[ ! -f .docs/features/core/malformed.worklog.md ]] \
  || fail "un status dupliqué (active puis done) doit être traité comme scellé : aucun worklog"

# 17. Fiche indexée `active` devenue illisible (plus de frontmatter) sans rebuild : état 2 ⇒ scellée,
#     aucun repli sur l'index (revue adverse n°10).
reindex_malformed_active
printf '# fiche sans frontmatter\n' > .docs/features/core/malformed.md
printf '{"feature":"core/malformed","file":"bad/y.ts","ts":"2026-09-22T00:07:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
[[ ! -f .docs/features/core/malformed.worklog.md ]] \
  || fail "une fiche illisible (sans frontmatter) doit être scellée, pas repliée sur l'index active : aucun worklog"

# 18. Graphie non canonique équivalente (`status : done` ajouté sous `status: active`, index `active`) :
#     yq lirait `done`, un grep `active` ; la capacité rend l'état 2 ⇒ scellée (revue n°11).
reindex_malformed_active
sed -i.bak 's/^title: Malformed$/title: Malformed\
status : done/' .docs/features/core/malformed.md
rm -f .docs/features/core/malformed.md.bak
grep -q '^status : done$' .docs/features/core/malformed.md || fail "précondition : graphie non canonique non écrite"
printf '{"feature":"core/malformed","file":"bad/y.ts","ts":"2026-09-22T00:08:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
[[ ! -f .docs/features/core/malformed.worklog.md ]] \
  || fail "une graphie non canonique de status doit être indéterminable (scellée) : aucun worklog"

echo "✅ test-auto-worklog-flush PASS"
