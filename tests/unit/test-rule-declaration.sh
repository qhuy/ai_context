#!/bin/bash
# test-rule-declaration.sh — workflow/rangement-regles-metier-et-decisions.
#
# Une fiche de type feature répond sur ses règles métier (external_refs :
# knowledge_applies, knowledge_proposes ou knowledge_none) quand elle est créée
# et quand elle est close, jamais sur une simple retouche ; les liens des fiches
# du changement existent. Couvre les huit critères de la fiche :
#   1. fiche créée sans déclaration : refusée (contrôle, commit, fin de tour) ;
#   2. même fiche avec « aucune règle métier » : acceptée ;
#   3. fiche existante retouchée sans déclaration : acceptée ;
#   4. clôture sans déclaration : refusée ;
#   5. lien vers une référence absente ou mal formé : refusé ;
#   6. la reprise lit la dernière entrée du journal, plus le journal entier ;
#   7. aucune fiche existante bloquée (jeu de fiches héritées) ;
#   8. les tests cités par la fiche restent verts (suite complète).
# Constats de la revue du lot : lot indexé (la version de travail ne masque pas
# l'index), erreur du contrôle (jamais une autorisation silencieuse), lien vers
# le hub (la fiche citée doit exister).
# S'y ajoutent : proposition vers une référence à créer dans un dépôt déclaré,
# fiches hors gestion de version (baseline), fusion et interrupteur de dépôt.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-rule-declaration.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"
unset AI_CONTEXT_NEIGHBOR_REPOS AI_CONTEXT_KNOWLEDGE_LINKS_STRICT AI_CONTEXT_KNOWLEDGE_RULE_DECLARATION \
  AI_CONTEXT_FEATURES_VCS_TRACKED AIC_DOC_GATE

fail() {
  echo "✗ $*" >&2
  exit 1
}

# shellcheck source=../fixtures/business-knowledge-corpus.sh
. "$repo_root/tests/fixtures/business-knowledge-corpus.sh"

make_repo() {
  local dir="$1" pid="$2"
  mkdir -p "$dir/.ai/scripts" "$dir/.ai/schema"
  cp "$repo_root"/.ai/scripts/*.sh "$dir/.ai/scripts/"
  cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$dir/.ai/schema/"
  printf 'docs_root: ".docs"\nproject_id: "%s"\n' "$pid" > "$dir/.ai/config.yml"
  (cd "$dir" && git init -q && git config user.email t@example.test && git config user.name t \
    && git config commit.gpgsign false)
}

# feat <dépôt> <scope> <id> <statut> <refs> [type] : fiche, et le dossier que touches: couvre.
feat() {
  local dir="$1" scope="$2" id="$3" fstatus="$4" refs="$5" ftype="${6:-feature}"
  _bk_feature "$dir" "$scope" "$id" "$fstatus" "Fiche $id" "[]" "$refs" "Corps de $id." "$ftype"
  mkdir -p "$dir/src/$scope/$id"
  : > "$dir/src/$scope/$id/x.ts"
}

decl() { (cd "$1" && shift && bash .ai/scripts/knowledge.sh check-links --declaration "$@" 2>&1); }
rc_of() { local rc=0; "$@" >/dev/null 2>&1 || rc=$?; echo "$rc"; }
commit_msg_rc() {
  local dir="$1" rc=0
  printf 'docs: essai\n' > "$tmp/msg"
  (cd "$dir" && bash .ai/scripts/check-commit-features.sh "$tmp/msg" >"$tmp/commit.out" 2>&1) || rc=$?
  echo "$rc"
}
stop_blocks() {
  (cd "$1" && printf '{}' | bash .ai/scripts/stop-doc-gate.sh 2>/dev/null) | grep '"decision":"block"' >/dev/null
}

# ─── Jeu de fiches héritées (critère 7) ─────────────────────────────────────
g="$tmp/g"
make_repo "$g" depot-g
feat "$g" crm ancienne active "external_refs: {}"
feat "$g" crm close done "external_refs: {}"
feat "$g" crm lien-casse active "external_refs:
  knowledge_applies: [feature://Bad/Majuscule]"
feat "$g" reference regle-a active "external_refs: {}" reference
(cd "$g" && git add -A && git commit -qm "etat herite")

[[ "$(rc_of decl "$g" --created --changed)" -eq 0 ]] || fail "critère 7 : un dépôt sans changement ne doit rien refuser"
[[ "$(rc_of bash -c "cd '$g' && bash .ai/scripts/check-features.sh --no-write")" -eq 0 ]] \
  || fail "critère 7 : check-features doit rester vert sur le jeu hérité"
[[ "$(rc_of bash -c "cd '$g' && bash .ai/scripts/knowledge.sh check-links --gate")" -eq 0 ]] \
  || fail "critère 7 : check-links --gate doit rester informatif sur le jeu hérité"
if stop_blocks "$g"; then fail "critère 7 : le contrôle de fin de tour bloque un dépôt sans changement"; fi

# ─── Critère 3 : retouche sans déclaration ─────────────────────────────────
printf '\nUne ligne de trace.\n' >> "$g/.docs/features/crm/ancienne.md"
out="$(decl "$g" --created --changed)" || fail "critère 3 : une retouche sans déclaration est refusée ($out)"
(cd "$g" && git add .docs/features/crm/ancienne.md)
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "critère 3 : le commit d'une retouche est refusé ($(cat "$tmp/commit.out"))"
if stop_blocks "$g"; then fail "critère 3 : la fin de tour bloque une retouche"; fi

# ─── Critère 5 : lien cassé sur une fiche retouchée (jamais sur le reste) ───
printf '\nTrace.\n' >> "$g/.docs/features/crm/lien-casse.md"
out="$(decl "$g" --changed || true)"
grep -q "lien mal formé" <<<"$out" || fail "critère 5 : lien mal formé non signalé ($out)"
[[ "$(rc_of decl "$g" --changed)" -eq 10 ]] || fail "critère 5 : un lien mal formé doit bloquer sur une fiche retouchée"
(cd "$g" && git checkout -q -- .docs/features/crm/lien-casse.md)
[[ "$(rc_of decl "$g" --changed)" -eq 0 ]] || fail "critère 7 : un lien mal formé hérité ne doit pas bloquer hors du changement"

# ─── Critère 1 : fiche créée sans déclaration ──────────────────────────────
feat "$g" crm neuve draft "external_refs:
  knowledge_none: \"\""
out="$(decl "$g" --created --changed || true)"
[[ "$(rc_of decl "$g" --created --changed)" -eq 10 ]] || fail "critère 1 : fiche créée sans réponse acceptée ($out)"
for word in knowledge_applies knowledge_proposes knowledge_none; do
  grep -q "$word" <<<"$out" || fail "critère 1 : le message ne nomme pas $word ($out)"
done
(cd "$g" && git add -A .docs/features/crm/neuve.md .docs/features/crm/ancienne.md)
[[ "$(commit_msg_rc "$g")" -eq 1 ]] || fail "critère 1 : le commit d'une fiche sans réponse est accepté"
grep -q "knowledge_none" "$tmp/commit.out" || fail "critère 1 : le commit ne nomme pas les trois réponses ($(cat "$tmp/commit.out"))"
stop_blocks "$g" || fail "critère 1 : la fin de tour ne bloque pas une fiche créée sans réponse"
# Fiche écrite sans gabarit : clé absente.
rm -f "$g/.docs/features/crm/neuve.md"
(cd "$g" && git rm -q --cached -f .docs/features/crm/neuve.md 2>/dev/null || true)
feat "$g" crm neuve draft "external_refs: {}"
[[ "$(rc_of decl "$g" --created --changed)" -eq 10 ]] || fail "critère 1 : fiche créée sans clé acceptée"

# ─── Critère 2 : « aucune règle métier », liens, contradiction ─────────────
feat "$g" crm neuve draft "external_refs:
  knowledge_none: \"fiche d'outil, aucune règle métier\""
(cd "$g" && git add -A .docs/features/crm/neuve.md)
out="$(decl "$g" --created --changed)" || fail "critère 2 : knowledge_none refusé ($out)"
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "critère 2 : commit avec knowledge_none refusé ($(cat "$tmp/commit.out"))"
if stop_blocks "$g"; then fail "critère 2 : fin de tour bloquée malgré knowledge_none"; fi
feat "$g" crm neuve draft "external_refs:
  knowledge_applies: [feature://reference/regle-a]"
[[ "$(rc_of decl "$g" --created --changed)" -eq 0 ]] || fail "critère 2 : knowledge_applies vers une référence existante refusé"
feat "$g" crm neuve draft "external_refs:
  knowledge_none: \"aucune règle\"
  knowledge_applies: [feature://reference/regle-a]"
out="$(decl "$g" --created --changed || true)"
grep -q "en même temps" <<<"$out" || fail "critère 2 : la combinaison knowledge_none et lien n'est pas refusée ($out)"
# Sans yq, la valeur reste lue : motif entre guillemets, avec « : » et « # ».
feat "$g" crm neuve draft "external_refs:
  knowledge_none: \"motif : détail # suite\""
[[ "$(rc_of decl "$g" --created --changed)" -eq 0 ]] || fail "critère 2 : motif avec « : » et « # » refusé"
# Réponse laissée vide sur une fiche déjà versionnée (copiée du gabarit) : refusée même hors création.
(cd "$g" && git add -A .docs/features/crm/neuve.md && git commit -qm "neuve")
feat "$g" crm neuve draft "external_refs:
  knowledge_none: \"\""
[[ "$(rc_of decl "$g" --changed)" -eq 10 ]] || fail "gabarit non répondu : une fiche modifiée dont la réponse est restée vide doit être refusée"
(cd "$g" && git checkout -q -- .docs/features/crm/neuve.md)

# ─── Critère 4 : clôture ───────────────────────────────────────────────────
[[ "$(rc_of decl "$g" crm/ancienne)" -eq 10 ]] || fail "critère 4 : clôture sans déclaration acceptée"
out="$(decl "$g" crm/ancienne || true)"
grep -q "knowledge_none" <<<"$out" || fail "critère 4 : le message de clôture ne nomme pas les trois réponses"
[[ "$(rc_of decl "$g" crm/close)" -eq 10 ]] || fail "critère 4 : une fiche déjà done sans déclaration doit être refusée à sa clôture explicite"
[[ "$(rc_of decl "$g" reference/regle-a)" -eq 0 ]] || fail "une fiche reference n'a pas à déclarer"
[[ "$(rc_of decl "$g" crm/inexistante)" -ne 0 ]] || fail "une fiche absente de l'index doit être refusée"
feat "$g" crm ancienne active "external_refs:
  knowledge_none: \"outil, aucune règle métier\""
[[ "$(rc_of decl "$g" crm/ancienne)" -eq 0 ]] || fail "critère 4 : clôture avec knowledge_none refusée"
# Interrupteur de dépôt et variable d'environnement.
feat "$g" crm ancienne active "external_refs: {}"
mkdir -p "$g/.ai/project"
printf 'knowledge:\n  rule_declaration: off\n' > "$g/.ai/project/config.yml"
[[ "$(rc_of decl "$g" crm/ancienne)" -eq 0 ]] || fail "knowledge.rule_declaration: off ne dispense pas le dépôt"
rm -f "$g/.ai/project/config.yml"
[[ "$(rc_of decl "$g" crm/ancienne)" -eq 10 ]] || fail "sans interrupteur, la déclaration est exigée par défaut"
[[ "$(rc_of bash -c "cd '$g' && AI_CONTEXT_KNOWLEDGE_RULE_DECLARATION=off bash .ai/scripts/knowledge.sh check-links --declaration crm/ancienne")" -eq 0 ]] \
  || fail "AI_CONTEXT_KNOWLEDGE_RULE_DECLARATION=off ne dispense pas le dépôt"

# ─── Critère 5 : référence absente ─────────────────────────────────────────
feat "$g" crm ancienne active "external_refs:
  knowledge_applies: [feature://reference/absente]"
out="$(decl "$g" crm/ancienne || true)"
grep -q "référence absente" <<<"$out" || fail "critère 5 : référence absente non signalée ($out)"
[[ "$(rc_of decl "$g" crm/ancienne)" -eq 10 ]] || fail "critère 5 : un lien vers une référence absente doit bloquer"
(cd "$g" && git checkout -q -- .docs/features/crm/ancienne.md)

# ─── Principe 3 : au commit, on juge ce qui est livré (l'index git) ─────────
(cd "$g" && git reset -q && git checkout -q -- . && git clean -qfd -- .docs src)
# (a) conforme sur le disque, non conforme dans l'index : refusé.
feat "$g" crm partielle draft "external_refs: {}"
(cd "$g" && git add -A .docs/features/crm/partielle.md)
feat "$g" crm partielle draft "external_refs:
  knowledge_none: \"corrigée seulement sur le disque\""
[[ "$(commit_msg_rc "$g")" -eq 1 ]] || fail "principe 3 : fiche non conforme dans l'index, corrigée seulement sur le disque, acceptée"
# (b) l'inverse : conforme dans l'index, non conforme sur le disque : accepté.
(cd "$g" && git add -A .docs/features/crm/partielle.md)
feat "$g" crm partielle draft "external_refs: {}"
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "principe 3 : fiche conforme dans l'index refusée à cause de sa version de travail ($(cat "$tmp/commit.out"))"
# Une modification non indexée d'une autre fiche ne fait pas refuser le commit.
printf '\nTrace.\n' >> "$g/.docs/features/crm/ancienne.md"
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "principe 3 : une retouche non indexée d'une autre fiche fait refuser le commit"
(cd "$g" && git checkout -q -- .docs/features/crm/ancienne.md && git reset -q && rm -f .docs/features/crm/partielle.md)
# (c) référence locale présente sur le disque, absente de l'index : refusé ; indexée : acceptée.
feat "$g" crm cible draft "external_refs:
  knowledge_none: \"cible\""
feat "$g" crm lieur draft "external_refs:
  knowledge_proposes: [feature://crm/cible]"
(cd "$g" && git add -A .docs/features/crm/lieur.md)
[[ "$(commit_msg_rc "$g")" -eq 1 ]] || fail "principe 3 : lien vers une fiche présente sur le disque mais absente de l'index accepté"
(cd "$g" && git add -A .docs/features/crm/cible.md)
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "principe 3 : lien vers une fiche indexée refusé ($(cat "$tmp/commit.out"))"
(cd "$g" && git reset -q && rm -f .docs/features/crm/lieur.md .docs/features/crm/cible.md)

# ─── Principe 1 : le verdict est le code de retour, jamais un texte ─────────
feat "$g" crm piege draft "external_refs:
  knowledge_applies: [\"RULE_DECLARATION: ok\", feature://reference/absente]"
(cd "$g" && git add -A .docs/features/crm/piege.md)
[[ "$(rc_of decl "$g" --created --changed)" -eq 10 ]] || fail "principe 1 : code de retour 10 attendu pour un lien cassé"
[[ "$(commit_msg_rc "$g")" -eq 1 ]] || fail "principe 1 : un lien dont le texte contient le marqueur de succès fait accepter le commit"
stop_blocks "$g" || fail "principe 1 : un lien dont le texte contient le marqueur de succès fait accepter la fin de tour"
(cd "$g" && git reset -q && rm -f .docs/features/crm/piege.md)

# ─── Principe 2 : fermé en cas de doute (lecture en échec = contrôle impossible) ──
mkdir -p "$tmp/failbin"
cat > "$tmp/failbin/git" <<'SHIM'
#!/bin/bash
# Fausse commande git : échoue pour la sous-commande demandée par AIC_FAIL_GIT.
for a in "$@"; do
  if [[ "$a" == "$AIC_FAIL_GIT" ]]; then echo "fatal: échec simulé de git $a" >&2; exit 128; fi
done
exec "$AIC_REAL_GIT" "$@"
SHIM
chmod +x "$tmp/failbin/git"
real_git="$(type -P git)"
feat "$g" crm lecture draft "external_refs:
  knowledge_none: \"aucune règle\""
for sub in status diff; do
  rc=0
  (cd "$g" && AIC_FAIL_GIT="$sub" AIC_REAL_GIT="$real_git" PATH="$tmp/failbin:$PATH" \
    bash .ai/scripts/knowledge.sh check-links --declaration --created --changed >"$tmp/fail.out" 2>&1) || rc=$?
  [[ "$rc" -eq 11 ]] || fail "principe 2 : échec simulé de git $sub : code 11 attendu, obtenu $rc ($(cat "$tmp/fail.out"))"
  grep -q "impossible" "$tmp/fail.out" || fail "principe 2 : la cause de l'échec de git $sub n'est pas nommée"
done
(cd "$g" && git add -A .docs/features/crm/lecture.md)
rc=0
(cd "$g" && AIC_FAIL_GIT=diff AIC_REAL_GIT="$real_git" PATH="$tmp/failbin:$PATH" \
  bash .ai/scripts/knowledge.sh check-links --declaration --staged --created --changed >"$tmp/fail.out" 2>&1) || rc=$?
[[ "$rc" -eq 11 ]] || fail "principe 2 : lot indexé illisible : code 11 attendu, obtenu $rc"
rc=0
printf 'docs: essai\n' > "$tmp/msg"
(cd "$g" && AIC_FAIL_GIT=diff AIC_REAL_GIT="$real_git" PATH="$tmp/failbin:$PATH" \
  bash .ai/scripts/check-commit-features.sh "$tmp/msg" >"$tmp/commit.out" 2>&1) || rc=$?
[[ "$rc" -eq 1 ]] || fail "principe 2 : le commit passe quand la lecture de l'index git échoue"
rc=0
out="$(cd "$g" && AIC_FAIL_GIT=status AIC_REAL_GIT="$real_git" PATH="$tmp/failbin:$PATH" printf '{}' | \
  AIC_FAIL_GIT=status AIC_REAL_GIT="$real_git" PATH="$tmp/failbin:$PATH" bash .ai/scripts/stop-doc-gate.sh 2>/dev/null)" || true
grep -q '"decision":"block"' <<<"$out" || fail "principe 2 : la fin de tour passe quand la lecture de git échoue ($out)"
(cd "$g" && git reset -q && rm -f .docs/features/crm/lecture.md)
# Erreur de configuration : même verdict.
cp "$g/.ai/config.yml" "$tmp/config.yml.bak"
printf 'neighbor_repos:\n  - x\n' >> "$g/.ai/config.yml"
feat "$g" crm erreur draft "external_refs:
  knowledge_none: \"aucune règle\""
(cd "$g" && git add -A .docs/features/crm/erreur.md .ai/config.yml)
[[ "$(rc_of decl "$g" --created --changed)" -eq 11 ]] || fail "principe 2 : configuration illisible : code 11 attendu"
[[ "$(commit_msg_rc "$g")" -eq 1 ]] || fail "principe 2 : une erreur du contrôle autorise le commit en silence"
grep -q "impossible" "$tmp/commit.out" || fail "principe 2 : l'erreur du contrôle n'est pas signalée ($(cat "$tmp/commit.out"))"
stop_blocks "$g" || fail "principe 2 : la fin de tour autorise en silence une erreur du contrôle"
cp "$tmp/config.yml.bak" "$g/.ai/config.yml"
(cd "$g" && git reset -q && rm -f .docs/features/crm/erreur.md)
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "sans fiche dans le lot, le contrôle ne doit rien refuser"

# ─── Principe 4 : la clôture n'est jamais devinée ──────────────────────────
# Une fiche déjà close, retouchée sans déclaration : rien aux hooks.
printf '\nCorrection documentaire.\n' >> "$g/.docs/features/crm/close.md"
[[ "$(rc_of decl "$g" --created --changed)" -eq 0 ]] || fail "principe 4 : la retouche d'une fiche close sans déclaration est refusée par le contrôle"
(cd "$g" && git add .docs/features/crm/close.md)
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "principe 4 : la retouche d'une fiche close est refusée au commit ($(cat "$tmp/commit.out"))"
if stop_blocks "$g"; then fail "principe 4 : la retouche d'une fiche close bloque la fin de tour"; fi
# Fiche close dont la réponse du gabarit est restée vide : retouchée, jamais exigée ; clôturée par appel explicite, refusée.
feat "$g" crm close done "external_refs:
  knowledge_none: \"\""
(cd "$g" && git add .docs/features/crm/close.md)
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "principe 4 : la retouche d'une fiche close à réponse vide est refusée au commit"
[[ "$(rc_of decl "$g" crm/close)" -eq 10 ]] || fail "principe 4 : l'appel explicite de clôture doit refuser une fiche sans déclaration"
(cd "$g" && git reset -q && git checkout -q -- .docs/features/crm/close.md)
# La gate qualité et le contrôle de livraison ne portent pas l'exigence ; feature-done seul la porte.
for f in .ai/workflows/quality-gate.md template/.ai/workflows/quality-gate.md.jinja \
         .agents/skills/aic-ship/workflow.md .claude/skills/aic-ship/workflow.md; do
  if grep -q -- "--declaration" "$repo_root/$f"; then fail "principe 4 : $f porte l'exigence de déclaration (la clôture ne se devine pas)"; fi
done
for f in .ai/workflows/feature-done.md template/.ai/workflows/feature-done.md.jinja; do
  grep -q -- "--declaration <scope" "$repo_root/$f" || fail "principe 4 : $f ne demande pas la déclaration à la clôture"
done

# ─── Lien vers le hub : la fiche citée doit exister ────────────────────────
_bk_rule "$g" crm regle-hub published verified "preuve" "Règle du hub" "Résumé du hub."
feat "$g" crm hub-ok draft "external_refs:
  knowledge_applies: [knowledge://crm/regle-hub]"
[[ "$(rc_of decl "$g" --created --changed)" -eq 0 ]] || fail "revue : lien knowledge:// vers une règle du hub existante refusé ($(decl "$g" --created --changed))"
feat "$g" crm hub-ok draft "external_refs:
  knowledge_applies: [knowledge://crm/absente-du-hub]"
out="$(decl "$g" --created --changed || true)"
[[ "$(rc_of decl "$g" --created --changed)" -eq 10 ]] || fail "revue : lien knowledge:// vers une règle absente du hub accepté ($out)"
feat "$g" crm hub-ok draft "external_refs:
  knowledge_applies: [knowledge://mal-forme]"
[[ "$(rc_of decl "$g" --created --changed)" -eq 10 ]] || fail "revue : lien knowledge:// mal formé accepté"
rm -f "$g/.docs/features/crm/hub-ok.md"

# ─── Fusion et rebase : aucun contrôle des fiches rejouées ─────────────────
feat "$g" crm rejouee draft "external_refs: {}"
(cd "$g" && git add -A .docs/features/crm/rejouee.md)
[[ "$(commit_msg_rc "$g")" -eq 1 ]] || fail "contrôle préalable : la fiche rejouée devrait être refusée hors fusion"
for op in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD; do
  : > "$g/.git/$op"
  [[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "exemption : un commit pendant $op ne doit pas être contrôlé"
  rm -f "$g/.git/$op"
done
mkdir -p "$g/.git/rebase-merge"
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "exemption : un commit pendant un rebase ne doit pas être contrôlé"
rmdir "$g/.git/rebase-merge"
[[ "$(commit_msg_rc "$g")" -eq 1 ]] || fail "exemption : hors opération en cours, la fiche rejouée doit de nouveau être refusée"

# ─── Proposition vers une référence à créer dans un dépôt déclaré ──────────
make_repo "$tmp/a" depot-a
make_repo "$tmp/b" depot-b
feat "$tmp/b" crm conditions active "external_refs: {}" reference
feat "$tmp/a" front ticket draft "external_refs:
  knowledge_proposes: [feature://depot-b/reference/nouvelle]"
export AI_CONTEXT_NEIGHBOR_REPOS="depot-b=$tmp/b"
# Dépôt non déclaré : fiche absente d'un dépôt lisible, refusée.
[[ "$(rc_of decl "$tmp/a" --created --changed)" -eq 10 ]] || fail "proposition vers un dépôt non déclaré : référence absente acceptée"
mkdir -p "$tmp/a/.ai/project"
printf 'knowledge:\n  reference_repos:\n    - billetterie|depot-b|docs/regles\n' > "$tmp/a/.ai/project/config.yml"
out="$(decl "$tmp/a" --created --changed)" || fail "proposition vers un dépôt déclaré refusée ($out)"
grep -q "référence à créer dans le dépôt depot-b" <<<"$out" || fail "proposition acceptée sans message « à créer » ($out)"
out="$(decl "$tmp/a" front/ticket || true)"
[[ "$(rc_of decl "$tmp/a" front/ticket)" -eq 10 ]] || fail "clôture : la proposition vers une référence toujours absente doit bloquer"
grep -q "reste absente" <<<"$out" || fail "clôture : message « reste absente » attendu ($out)"
feat "$tmp/a" front ticket draft "external_refs:
  knowledge_applies: [feature://depot-b/reference/nouvelle]"
[[ "$(rc_of decl "$tmp/a" --created --changed)" -eq 10 ]] || fail "knowledge_applies vers une référence absente doit bloquer"
# Référence créée : la clôture passe.
feat "$tmp/b" reference nouvelle active "external_refs: {}" reference
feat "$tmp/a" front ticket draft "external_refs:
  knowledge_proposes: [feature://depot-b/reference/nouvelle]"
[[ "$(rc_of decl "$tmp/a" front/ticket)" -eq 0 ]] || fail "clôture : la proposition vers une référence créée est refusée"
# Dépôt voisin illisible sur le poste : informatif.
export AI_CONTEXT_NEIGHBOR_REPOS="depot-b=$tmp/absent"
feat "$tmp/a" front ticket draft "external_refs:
  knowledge_proposes: [feature://depot-b/reference/autre]"
[[ "$(rc_of decl "$tmp/a" front/ticket)" -eq 0 ]] || fail "un dépôt voisin illisible ne doit pas bloquer"
unset AI_CONTEXT_NEIGHBOR_REPOS

# ─── Fiches hors gestion de version : baseline ─────────────────────────────
o="$tmp/o"
make_repo "$o" depot-o
feat "$o" crm ancienne active "external_refs: {}"
printf '.docs/\n.ai/\nsrc/\n' >> "$o/.git/info/exclude"
export AI_CONTEXT_FEATURES_VCS_TRACKED=false
[[ "$(rc_of decl "$o" --created --changed)" -eq 0 ]] || fail "hors VCS sans baseline : aucun contrôle attendu"
(cd "$o" && bash .ai/scripts/docs-baseline.sh --write >/dev/null)
printf '\nTrace.\n' >> "$o/.docs/features/crm/ancienne.md"
[[ "$(rc_of decl "$o" --created --changed)" -eq 0 ]] || fail "hors VCS : une retouche ne doit pas exiger de déclaration"
feat "$o" crm neuve draft "external_refs: {}"
[[ "$(rc_of decl "$o" --created --changed)" -eq 10 ]] || fail "hors VCS : une fiche absente de la baseline sans déclaration doit être refusée"
feat "$o" crm neuve draft "external_refs:
  knowledge_none: \"aucune règle\""
[[ "$(rc_of decl "$o" --created --changed)" -eq 0 ]] || fail "hors VCS : fiche déclarée refusée"
unset AI_CONTEXT_FEATURES_VCS_TRACKED

# ─── Inventaire « moment × source » : une vérification par cellule corrigée ──
# Voir le journal de la fiche (« Inventaire des lectures du contrôle »).

# Fiches non suivies par git : le vrai hook de commit les juge sur les fichiers de travail.
n2="$tmp/n2"
make_repo "$n2" depot-n2
mkdir -p "$n2/.ai/project"
printf 'features:\n  vcs_tracked: false\n' > "$n2/.ai/project/config.yml"
feat "$n2" crm ancienne active "external_refs: {}"
printf '.docs/\n.ai/\nsrc/\n' >> "$n2/.git/info/exclude"
(cd "$n2" && bash .ai/scripts/docs-baseline.sh --write >/dev/null)
feat "$n2" crm neuve draft "external_refs: {}"
[[ "$(commit_msg_rc "$n2")" -eq 1 ]] || fail "N2 : le commit laisse passer une fiche neuve ignorée par git et sans déclaration"
stop_blocks "$n2" || fail "N2 : la fin de tour ne bloque pas la fiche neuve sans déclaration"
feat "$n2" crm neuve draft "external_refs:
  knowledge_none: \"aucune règle\""
[[ "$(commit_msg_rc "$n2")" -eq 0 ]] || fail "N2 : le commit refuse la fiche neuve ignorée par git déclarée ($(cat "$tmp/commit.out"))"
# Baseline illisible : jamais « toutes les fiches sont nouvelles » ni « rien n'a changé ».
cp "$n2/.ai/.docs-baseline.json" "$tmp/baseline.bak"
printf 'pas du json' > "$n2/.ai/.docs-baseline.json"
[[ "$(rc_of decl "$n2" --created --changed)" -eq 11 ]] || fail "baseline illisible : code 11 attendu"
[[ "$(commit_msg_rc "$n2")" -eq 1 ]] || fail "baseline illisible : le commit passe en silence"
stop_blocks "$n2" || fail "baseline illisible : la fin de tour passe en silence"
cp "$tmp/baseline.bak" "$n2/.ai/.docs-baseline.json"

# Dépôt hors gestion de version (aucun git) : le contrôle lit la baseline seule.
nv="$tmp/nv"
mkdir -p "$nv/.ai/scripts" "$nv/.ai/schema" "$nv/.ai/project"
cp "$repo_root"/.ai/scripts/*.sh "$nv/.ai/scripts/"
cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$nv/.ai/schema/"
printf 'docs_root: ".docs"\nproject_id: "depot-nv"\n' > "$nv/.ai/config.yml"
printf 'features:\n  vcs_tracked: false\n' > "$nv/.ai/project/config.yml"
feat "$nv" crm ancienne active "external_refs: {}"
export AI_CONTEXT_VCS_PROVIDER=none
[[ "$(rc_of decl "$nv" --created --changed)" -eq 0 ]] || fail "sans gestion de version : le contrôle doit lire la baseline, pas échouer ($(decl "$nv" --created --changed))"
(cd "$nv" && bash .ai/scripts/docs-baseline.sh --write >/dev/null)
feat "$nv" crm neuve draft "external_refs: {}"
[[ "$(rc_of decl "$nv" --created --changed)" -eq 10 ]] || fail "sans gestion de version : une fiche neuve sans déclaration doit être refusée"
# La fin de tour ne s'exécute pas du tout sans gestion de version (stop-doc-gate.sh : « provider none => exit 0 »).
if stop_blocks "$nv"; then fail "sans gestion de version : la fin de tour ne s'exécute pas, elle ne peut pas bloquer"; fi
unset AI_CONTEXT_VCS_PROVIDER

# Liste de dépôts de référence mal formée : contrôle impossible, jamais une liste vide.
rr="$tmp/rr"
make_repo "$rr" depot-rr
mkdir -p "$rr/.ai/project"
printf 'knowledge:\n  reference_repos: pasuneliste\n' > "$rr/.ai/project/config.yml"
feat "$rr" front ticket draft "external_refs:
  knowledge_proposes: [feature://depot-b/reference/nouvelle]"
[[ "$(rc_of decl "$rr" --created --changed)" -eq 11 ]] || fail "knowledge.reference_repos mal formée : code 11 attendu ($(decl "$rr" --created --changed))"

# Fiche du changement que l'index des fiches ne sait pas lire : jamais ignorée.
bf="$tmp/bf"
make_repo "$bf" depot-bf
mkdir -p "$bf/.docs/features/crm"
printf -- '---\nid: cassee\nscope: crm\ntitle: "Cassee\nstatus: draft\ntype: feature\n---\n\nCorps.\n' > "$bf/.docs/features/crm/cassee.md"
[[ "$(rc_of decl "$bf" --created --changed)" -eq 11 ]] || fail "fiche illisible dans le changement : code 11 attendu ($(decl "$bf" --created --changed))"

# Au commit, la configuration est celle de l'index, pas celle du disque.
cf="$tmp/cf"
make_repo "$cf" depot-cf
mkdir -p "$cf/.ai/project"
printf 'knowledge:\n  rule_declaration: required\n' > "$cf/.ai/project/config.yml"
(cd "$cf" && git add -A && git commit -qm base)
printf 'knowledge:\n  rule_declaration: off\n' > "$cf/.ai/project/config.yml"
feat "$cf" crm neuve draft "external_refs: {}"
(cd "$cf" && git add .docs/features/crm/neuve.md)
[[ "$(commit_msg_rc "$cf")" -eq 1 ]] || fail "config : la dispense écrite seulement sur le disque ne doit pas valoir au commit"
(cd "$cf" && git add .ai/project/config.yml)
[[ "$(commit_msg_rc "$cf")" -eq 0 ]] || fail "config : la dispense indexée doit valoir au commit ($(cat "$tmp/commit.out"))"

# Au commit, la règle du hub du dépôt courant est celle de l'index, pas celle du disque.
hb="$tmp/hb"
make_repo "$hb" depot-hb
_bk_rule "$hb" crm regle-indexee published verified "preuve" "Règle indexée" "Résumé."
(cd "$hb" && git add -A && git commit -qm base)
_bk_rule "$hb" crm regle-neuve published verified "preuve" "Règle neuve" "Résumé."
feat "$hb" crm cite-neuve draft "external_refs:
  knowledge_applies: [knowledge://crm/regle-neuve]"
(cd "$hb" && git add .docs/features/crm/cite-neuve.md)
[[ "$(commit_msg_rc "$hb")" -eq 1 ]] || fail "hub : une règle présente sur le disque mais absente de l'index ne doit pas valoir au commit"
(cd "$hb" && git add knowledge/crm/regle-neuve.md)
[[ "$(commit_msg_rc "$hb")" -eq 0 ]] || fail "hub : une règle indexée doit valoir au commit ($(cat "$tmp/commit.out"))"
(cd "$hb" && git reset -q && rm -f knowledge/crm/regle-neuve.md .docs/features/crm/cite-neuve.md)
feat "$hb" crm cite-indexee draft "external_refs:
  knowledge_applies: [knowledge://crm/regle-indexee]"
(cd "$hb" && git add .docs/features/crm/cite-indexee.md && rm -f knowledge/crm/regle-indexee.md)
[[ "$(commit_msg_rc "$hb")" -eq 0 ]] || fail "hub : une règle indexée mais retirée du disque doit valoir au commit ($(cat "$tmp/commit.out"))"
# Hub extérieur au dépôt : lu sur le disque, état assumé.
(cd "$hb" && git reset -q && rm -f .docs/features/crm/cite-indexee.md)
ext="$tmp/hub-exterieur"
_bk_rule "$ext" crm regle-ext published verified "preuve" "Règle extérieure" "Résumé."
feat "$hb" crm cite-ext draft "external_refs:
  knowledge_applies: [knowledge://crm/regle-ext]"
(cd "$hb" && git add .docs/features/crm/cite-ext.md)
rc=0
(cd "$hb" && AI_CONTEXT_KNOWLEDGE_HUB="$ext" bash .ai/scripts/check-commit-features.sh "$tmp/msg" >"$tmp/ext.out" 2>&1) || rc=$?
[[ "$rc" -eq 0 ]] || fail "hub extérieur : la règle présente sur le disque du hub doit valoir ($(cat "$tmp/ext.out"))"

# Cinquième passe : tout ce qui appartient au dépôt courant est lu dans le contenu du commit.
# N1 : le réglage qui choisit la source des fiches est celui de la configuration indexée.
n1="$tmp/n1"
make_repo "$n1" depot-n1
mkdir -p "$n1/.ai/project"
printf 'knowledge:\n  rule_declaration: required\n' > "$n1/.ai/project/config.yml"
(cd "$n1" && git add .ai/project/config.yml && git commit -qm base)
printf 'features:\n  vcs_tracked: false\n' >> "$n1/.ai/project/config.yml"
feat "$n1" crm neuve draft "external_refs: {}"
(cd "$n1" && git add .docs/features/crm/neuve.md)
# La correction n'existe que sur le disque : le commit enregistre la version fautive de l'index.
feat "$n1" crm neuve draft "external_refs:
  knowledge_none: \"aucune règle\""
[[ "$(commit_msg_rc "$n1")" -eq 1 ]] || fail "N1 : un réglage vcs_tracked écrit seulement sur le disque change la source des fiches du commit"
feat "$n1" crm neuve draft "external_refs:
  knowledge_none: \"aucune règle\""
(cd "$n1" && git add .docs/features/crm/neuve.md)
[[ "$(commit_msg_rc "$n1")" -eq 0 ]] || fail "N1 : fiche indexée déclarée refusée ($(cat "$tmp/commit.out"))"
# Sens inverse : l'index dit « fiches non suivies », le disque dit l'inverse.
n1r="$tmp/n1r"
make_repo "$n1r" depot-n1r
mkdir -p "$n1r/.ai/project"
printf 'features:\n  vcs_tracked: false\n' > "$n1r/.ai/project/config.yml"
(cd "$n1r" && git add .ai/project/config.yml && git commit -qm base)
feat "$n1r" crm ancienne active "external_refs: {}"
printf '.docs/\nsrc/\n' >> "$n1r/.git/info/exclude"
(cd "$n1r" && bash .ai/scripts/docs-baseline.sh --write >/dev/null)
printf 'features:\n  vcs_tracked: true\n' > "$n1r/.ai/project/config.yml"
feat "$n1r" crm neuve draft "external_refs: {}"
[[ "$(commit_msg_rc "$n1r")" -eq 1 ]] || fail "N1 inverse : la configuration indexée (fiches non suivies) doit valoir au commit"

# P7 : le hub du dépôt courant est lu dans l'index, même sans aucun fichier suivi.
h2="$tmp/h2"
make_repo "$h2" depot-h2
_bk_rule "$h2" crm regle-disque published verified "preuve" "Règle sur le disque" "Résumé."
feat "$h2" crm cite draft "external_refs:
  knowledge_applies: [knowledge://crm/regle-disque]"
(cd "$h2" && git add .docs/features/crm/cite.md)
[[ "$(commit_msg_rc "$h2")" -eq 1 ]] || fail "P7 : un hub entièrement non préparé ne doit pas valoir au commit"
(cd "$h2" && git add knowledge/crm/regle-disque.md)
[[ "$(commit_msg_rc "$h2")" -eq 0 ]] || fail "P7 : la règle préparée doit valoir ($(cat "$tmp/commit.out"))"
(cd "$h2" && git add .ai/config.yml && git commit -qm base)
(cd "$h2" && git rm -q --cached knowledge/crm/regle-disque.md)
feat "$h2" crm cite draft "external_refs:
  knowledge_applies: [knowledge://crm/regle-disque]
  knowledge_none: \"\""
feat "$h2" crm cite2 draft "external_refs:
  knowledge_applies: [knowledge://crm/regle-disque]"
(cd "$h2" && git add .docs/features/crm/cite2.md)
[[ -f "$h2/knowledge/crm/regle-disque.md" ]] || fail "préparation du test P7 : fichier local attendu"
[[ "$(commit_msg_rc "$h2")" -eq 1 ]] || fail "P7 : la suppression préparée de la dernière règle (fichier gardé en local) doit refuser le lien"
# Fiches non suivies : le hub du dépôt courant est tout de même lu dans l'index.
feat "$n2" crm cite-hub draft "external_refs:
  knowledge_applies: [knowledge://crm/regle-n2]"
_bk_rule "$n2" crm regle-n2 published verified "preuve" "Règle n2" "Résumé."
[[ "$(commit_msg_rc "$n2")" -eq 1 ]] || fail "hub, fiches non suivies : une règle non préparée ne doit pas valoir au commit"
(cd "$n2" && git add knowledge/crm/regle-n2.md)
[[ "$(commit_msg_rc "$n2")" -eq 0 ]] || fail "hub, fiches non suivies : la règle préparée doit valoir ($(cat "$tmp/commit.out"))"
(cd "$n2" && git reset -q && rm -f knowledge/crm/regle-n2.md .docs/features/crm/cite-hub.md)

# Sixième passe. N1 : l'échec du comptage des fiches du contrôle ne supprime pas le contrôle des liens.
real_jq="$(type -P jq)"
mkdir -p "$tmp/jqbin"
cat > "$tmp/jqbin/jq" <<'SHIM'
#!/bin/bash
# Fait échouer, une seule fois par essai, l'appel `jq length` (comptage seul).
if [[ ( "$*" == "length" || "$*" == "-b length" ) && -n "${AIC_JQ_FAIL_ONCE:-}" && ! -e "$AIC_JQ_FAIL_ONCE" ]]; then
  : > "$AIC_JQ_FAIL_ONCE"
  exit 5
fi
exec "$AIC_REAL_JQ" "$@"
SHIM
chmod +x "$tmp/jqbin/jq"
jqfail() { rm -f "$tmp/jqonce"; (cd "$1" && shift && AIC_JQ_FAIL_ONCE="$tmp/jqonce" AIC_REAL_JQ="$real_jq" PATH="$tmp/jqbin:$PATH" "$@"); }
cn="$tmp/cn"
make_repo "$cn" depot-cn
feat "$cn" crm lien-casse draft "external_refs:
  knowledge_applies: [feature://Bad/Majuscule]"
[[ "$(rc_of decl "$cn" --created --changed)" -eq 10 ]] || fail "N1 : contrôle préalable, le lien mal formé doit être refusé"
rc=0
jqfail "$cn" bash .ai/scripts/knowledge.sh check-links --declaration --created --changed >"$tmp/jq.out" 2>&1 || rc=$?
[[ "$rc" -eq 11 ]] || fail "N1 : l'échec du comptage doit donner 11, obtenu $rc ($(cat "$tmp/jq.out"))"
(cd "$cn" && git add .docs/features/crm/lien-casse.md)
rc=0
printf 'docs: essai\n' > "$tmp/msg"
jqfail "$cn" bash .ai/scripts/check-commit-features.sh "$tmp/msg" >"$tmp/jq.out" 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || fail "N1 : le commit doit s'arrêter quand le comptage échoue (code $rc)"
out="$(jqfail "$cn" bash -c "printf '{}' | bash .ai/scripts/stop-doc-gate.sh" 2>/dev/null)" || true
grep -q '"decision":"block"' <<<"$out" || fail "N1 : la fin de tour doit bloquer quand le comptage échoue ($out)"

# N2 : seules les relations applies et proposes (ou knowledge_none) valent réponse ; le champ historique knowledge n'est qu'un lien.
n2l="$tmp/n2l"
make_repo "$n2l" depot-n2l
feat "$n2l" reference existante active "external_refs: {}" reference
feat "$n2l" crm ancienne draft "external_refs:
  knowledge: [feature://reference/existante]"
(cd "$n2l" && git add -A && git commit -qm base)
printf '\nRetouche.\n' >> "$n2l/.docs/features/crm/ancienne.md"
[[ "$(rc_of decl "$n2l" --created --changed)" -eq 0 ]] || fail "N2 : la retouche d'une fiche existante qui ne porte que « knowledge » doit être acceptée"
(cd "$n2l" && git add .docs/features/crm/ancienne.md)
[[ "$(commit_msg_rc "$n2l")" -eq 0 ]] || fail "N2 : le commit d'une retouche avec « knowledge » seul est refusé ($(cat "$tmp/commit.out"))"
[[ "$(rc_of decl "$n2l" crm/ancienne)" -eq 10 ]] || fail "N2 : la clôture avec « knowledge » seul doit être refusée"
(cd "$n2l" && git reset -q && git checkout -q -- .docs/features/crm/ancienne.md)
feat "$n2l" crm neuve draft "external_refs:
  knowledge: [feature://reference/existante]"
[[ "$(rc_of decl "$n2l" --created --changed)" -eq 10 ]] || fail "N2 : une création avec « knowledge » seul doit être refusée"
(cd "$n2l" && git add .docs/features/crm/neuve.md)
[[ "$(commit_msg_rc "$n2l")" -eq 1 ]] || fail "N2 : le commit d'une création avec « knowledge » seul doit être refusé"
feat "$n2l" crm neuve draft "external_refs:
  knowledge: [feature://reference/existante]
  knowledge_none: \"aucune règle\""
[[ "$(rc_of decl "$n2l" --created --changed)" -eq 0 ]] || fail "N2 : « knowledge » avec knowledge_none doit être accepté"
feat "$n2l" crm neuve draft "external_refs:
  knowledge: [feature://reference/absente]
  knowledge_none: \"aucune règle\""
[[ "$(rc_of decl "$n2l" --created --changed)" -eq 10 ]] || fail "N2 : le lien historique cassé reste contrôlé"

# N3 : la lecture dans l'index suit la racine réelle de la cible, quelle que soit la forme du lien.
n3="$tmp/n3"
make_repo "$n3" depot-n3
feat "$n3" reference existante active "external_refs: {}" reference
(cd "$n3" && git add -A && git commit -qm base)
export AI_CONTEXT_NEIGHBOR_REPOS="self=$n3"
for form in "feature://reference/existante" "feature://self/reference/existante"; do
  feat "$n3" crm "cite" draft "external_refs:
  knowledge_applies: [$form]"
  (cd "$n3" && git add .docs/features/crm/cite.md)
  [[ "$(commit_msg_rc "$n3")" -eq 0 ]] || fail "N3 : la forme $form vers une référence versionnée doit passer ($(cat "$tmp/commit.out"))"
done
(cd "$n3" && git rm -q --cached .docs/features/reference/existante.md)
for form in "feature://reference/existante" "feature://self/reference/existante"; do
  feat "$n3" crm "cite" draft "external_refs:
  knowledge_applies: [$form]"
  (cd "$n3" && git add .docs/features/crm/cite.md)
  [[ -f "$n3/.docs/features/reference/existante.md" ]] || fail "préparation N3 : fichier local attendu"
  [[ "$(commit_msg_rc "$n3")" -eq 1 ]] || fail "N3 : la forme $form doit être refusée quand la suppression de la référence est préparée"
done
unset AI_CONTEXT_NEIGHBOR_REPOS

# ─── Critère 6 : reprise bornée au dernier journal ─────────────────────────
for f in .ai/workflows/feature-resume.md template/.ai/workflows/feature-resume.md.jinja \
         .ai/workflows/feature-done.md template/.ai/workflows/feature-done.md.jinja; do
  if grep -E "worklog.*\*\*en entier\*\*|worklog.*en entier" "$repo_root/$f" >/dev/null; then
    fail "critère 6 : $f demande encore le journal en entier"
  fi
  grep -q "dernière entrée" "$repo_root/$f" || fail "critère 6 : $f ne borne pas la lecture à la dernière entrée"
done

# ─── Index et recherche : knowledge_none ne produit aucune ligne de règle ──
s="$tmp/s"
make_repo "$s" depot-s
cp "$repo_root/.ai/scripts/features-search.sh" "$s/.ai/scripts/" 2>/dev/null || true
feat "$s" crm relance-none active "external_refs:
  knowledge_none: \"aucune règle métier\""
feat "$s" crm relance-libre active "external_refs: {}"
(cd "$s" && bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1)
jq -e '.features[] | select(.id == "relance-none") | .external_refs.knowledge_none == "aucune règle métier"' "$s/.ai/.feature-index.json" >/dev/null \
  || fail "l'index doit porter knowledge_none tel quel"
res="$(cd "$s" && bash .ai/scripts/features-search.sh --json relance 2>/dev/null)"
jq -e 'all(.[]; has("rules") | not)' <<<"$res" >/dev/null || fail "knowledge_none ne doit produire aucun champ rules ($res)"
txt="$(cd "$s" && bash .ai/scripts/features-search.sh relance 2>/dev/null)"
if grep -q "règle" <<<"$txt"; then fail "knowledge_none ne doit produire aucune ligne de règle"; fi

echo "✅ test-rule-declaration PASS"
