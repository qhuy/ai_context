#!/bin/bash
# test-knowledge-reference-review.sh — workflow/knowledge-reference-extraction, lot 3.
#
# Couvre :
# - le calcul de la relecture et des incohérences ouvertes d'une référence,
#   depuis son corps (knowledge_reference_review_json) : ligne « règle relue
#   par » de la section Historique / décisions (la plus récente fait foi),
#   lignes du tableau « Incohérences ouvertes », blocs de code ignorés, même
#   résultat en locale C et UTF-8 ;
# - l'étiquette de features-search.sh : « non relue » et nombre
#   d'incohérences, champ JSON `review` présent seulement sur une fiche
#   reference ou contract ;
# - check-links : `stale_divergence` pour une incohérence qui cite une fiche
#   locale absente ou close, rien pour une fiche présente ou un autre dépôt ;
#   avec --reviews : `unreviewed_reference` (ni relecture ni bandeau, en
#   synthèse : chaque manque détaillé reste signalé),
#   `cross_review_missing` (bandeau sans relecture croisée),
#   `cross_review_invalid` (verdict défavorable, même fournisseur, extracteur
#   non déclaré, preuve introuvable) ; brouillon et contrat technique ignorés ;
# - confinement du rapport de relecture croisée : chemin absolu, « .. »,
#   autre dossier, rapport ou dossier review lien symbolique refusés ;
# - fiche illisible : le lecteur échoue sans sortie ; la commande publique
#   échoue fermé (index indisponible) en modes normal, --strict et --gate ;
# - fournisseurs : variantes versionnées rattachées (gpt5, claude-3-5-sonnet,
#   gemini-2-5-pro) ; relecteur de la ligne et de l'en-tête du rapport du
#   même fournisseur ;
# - commentaires HTML et blocs de code indentés ignorés ; une clôture
#   indentée de quatre espaces n'ouvre pas de bloc ;
# - signature métier valide seulement avec un rapport de vérification ;
#   rapport lié à la révision déclarée, comparé à la production et scellé
#   par l'empreinte de la règle (historique, incohérences, bandeau et
#   frontmatter hors empreinte) ; commande `knowledge fingerprint` ;
# - recherche : lecteur absent ou en erreur ⇒ « état inconnu », référence
#   comme contrat ; check-links ordinaire ⇒ `divergences_unavailable` ;
# - extracteur exigé pour la signature ; la plus récente en date fait foi,
#   ambiguïté refusée ; `production: différente` nomme une incohérence
#   ouverte ; rapport avec « ## Éléments vérifiés » citant `<fichier>:<ligne>` ;
# - blocs de code à tildes ou accents graves ignorés, clôture compatible ;
# - contrat technique sans étiquette, contrat métier étiqueté.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-review.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"
unset AI_CONTEXT_NEIGHBOR_REPOS AI_CONTEXT_KNOWLEDGE_HUB

fail() {
  echo "✗ $*" >&2
  exit 1
}

p="$tmp/p"
mkdir -p "$p/.ai/scripts" "$p/.ai/schema" "$p/.docs/features/reference" "$p/.docs/features/back" "$p/.docs/features/core" "$p/hub/knowledge"
for script in _lib.sh _vcs.sh _knowledge.sh _knowledge-review.sh check-knowledge.sh build-knowledge-index.sh knowledge.sh build-feature-index.sh features-search.sh; do
  cp "$repo_root/.ai/scripts/$script" "$p/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$p/.ai/schema/"
printf 'docs_root: ".docs"\nproject_id: "review-test"\n' > "$p/.ai/config.yml"

fiche() {
  # fiche <chemin> <scope> <id> <type> <statut> <titre> ; corps sur stdin.
  {
    printf -- '---\nid: %s\nscope: %s\ntitle: "%s"\nstatus: %s\ntype: %s\n' "$3" "$2" "$6" "$5" "$4"
    printf 'keywords:\n  - %s\ndepends_on: []\ntouches: []\n---\n\n' "$6"
    cat
  } > "$p/.docs/features/$1"
}

fiche reference/vente-seuil-plafond.md reference vente-seuil-plafond reference active "plafond de revente vendeur" <<'EOF'
> Règle décrite d'après le code, non relue par le métier.

# Plafond de revente

## Incohérences ouvertes

| ID | Nature | Fiche | Constat | Question |
|---|---|---|---|---|
| I1 | règle |  | le code compte deux années | une seule année voulue ? |
| `I2` | copie | `feature://back/ecran-plafond` l.10-12 | la fiche dit 3 000 | lequel ? |
| I3 | copie | `feature://back/fiche-disparue` l.4 | la fiche dit 1 000 | lequel ? |
| I4 | copie | `feature://back/fiche-close` l.4 | la fiche dit 500 | lequel ? |
| I5 | copie | `feature://autre-depot/back/x` l.1 | autre dépôt | lequel ? |
|  |  |  |  |  |

```markdown
## Historique / décisions
- 2026-01-01 : règle relue par exemple-dans-un-bloc — sans effet.
```

## Historique / décisions

- 2026-11-28 : extraite du code.
EOF

fiche reference/vente-seuil-relu.md reference vente-seuil-relu reference active "seuil relu vendeur" <<'EOF'
# Seuil relu

Révision du code lue : r1.

## Incohérences ouvertes

| ID | Nature | Fiche | Constat | Question |
|---|---|---|---|---|

## Historique / décisions

- 2026-10-30 : règle extraite du code par claude.
- 2026-11-01 : règle relue par equipe-a — ticket 1.
- 2026-11-20 : règle relue par equipe-b, rapport `vente-seuil-relu/review/v.md`.
- 2026-11-25 : signatures ajoutées.
EOF

fiche back/ecran-plafond.md back ecran-plafond feature active "écran plafond vendeur" <<'EOF'
# Écran
EOF
fiche back/fiche-close.md back fiche-close feature deprecated "fiche close plafond" <<'EOF'
# Close
EOF

fiche reference/vente-seuil-croisee.md reference vente-seuil-croisee reference active "seuil croisee vendeur" <<'EOF'
> Règle décrite d'après le code, non relue par le métier.

# Seuil relu par un second modèle

- Révision du code lue : `r1`

## Historique / décisions

- 2026-11-26 : règle extraite du code par claude (sonnet), essai.
- 2026-11-27 : relecture croisée par codex — `vente-seuil-croisee/review/2026-11-27-x.md`, verdict go.
- 2026-11-28 : relecture croisée par  — sans relecteur.
EOF
mkdir -p "$p/.docs/features/reference/vente-seuil-croisee/review"
printf -- '---\nreviewer: codex\nverdict: go\nrevision: r1\nproduction: identique\nreference_sha256: @auto\n---\n\n## Éléments vérifiés\n\n- seuil : `src/regle.sql:12`\n' > "$p/.docs/features/reference/vente-seuil-croisee/review/2026-11-27-x.md"
mkdir -p "$p/.docs/features/reference/vente-seuil-relu/review"
printf -- '---\nreviewer: codex\nverdict: go avec réserves\nrevision: r1\nproduction: identique\nreference_sha256: @auto\n---\n\n## Éléments vérifiés\n\n- seuil : `src/regle.sql:12`\n' > "$p/.docs/features/reference/vente-seuil-relu/review/v.md"
report() {
  # report <id> <fichier> <reviewer> <verdict> [révision] [production] :
  # rapport avec en-tête complet ; l'empreinte @auto est scellée plus bas,
  # une fois la fiche écrite.
  mkdir -p "$p/.docs/features/reference/$1/review"
  printf -- '---\nreviewer: %s\nverdict: %s\nrevision: %s\nproduction: %s\nreference_sha256: @auto\n---\n\n## Éléments vérifiés\n\n- seuil : `src/regle.sql:12`\n' \
    "$3" "$4" "${5-r1}" "${6-identique}" > "$p/.docs/features/reference/$1/review/$2"
}
report croisee-bloquee r.md codex blocked
report croisee-meme-modele r.md codex go
report croisee-sans-extracteur r.md codex go
report croisee-contredit r.md codex "go avec réserves"
mkdir -p "$p/.docs/features/reference/croisee-sans-entete/review"
echo "revue sans en-tête" > "$p/.docs/features/reference/croisee-sans-entete/review/r.md"
report autre-fiche r.md codex go
report croisee-apostrophes r.md "'codex'" go
report c1-sans-bandeau r.md codex go
report c1-sans-section r.md codex go
report c1-sans-les-deux r.md codex go
report c1-complet r.md codex go
# Rapports hors du dossier gouverné, atteints par lien symbolique : un
# rapport lien, un dossier review lien (chemin court et chemin depuis la
# racine). Le rapport visé est valide : seul le confinement le refuse.
mkdir -p "$tmp/dehors/review"
printf -- '---\nreviewer: codex\nverdict: go\nrevision: r1\nproduction: identique\nreference_sha256: @auto\n---\n\n## Éléments vérifiés\n\n- seuil : `src/regle.sql:12`\n' > "$tmp/dehors/review/r.md"
mkdir -p "$p/.docs/features/reference/croisee-lien-rapport/review"
ln -s "$tmp/dehors/review/r.md" "$p/.docs/features/reference/croisee-lien-rapport/review/r.md"
mkdir -p "$p/.docs/features/reference/croisee-lien-dossier" "$p/.docs/features/reference/croisee-lien-racine"
ln -s "$tmp/dehors/review" "$p/.docs/features/reference/croisee-lien-dossier/review"
ln -s "$tmp/dehors/review" "$p/.docs/features/reference/croisee-lien-racine/review"

xref() {
  # xref <id> <statut> <lignes d'historique> [bandeau 0|1] [section 0|1] ;
  # par défaut bandeau et section des incohérences présents.
  {
    [[ "${4:-1}" == 1 ]] && printf '%s\n\n' "> Règle décrite d'après le code, non relue par le métier."
    printf '# %s\n\nRévision du code lue : r1\n\n' "$1"
    [[ "${5:-1}" == 1 ]] && printf '%s\n\n%s\n%s\n\n' "## Incohérences ouvertes" "| ID | Nature | Fiche | Constat | Question |" "|---|---|---|---|---|"
    printf '## Historique / décisions\n\n%s\n' "$3"
  } | fiche "reference/$1.md" reference "$1" reference "$2" "$1 vendeur"
}
xref croisee-bloquee active $'- 2026-11-26 : règle extraite du code par claude.\n- 2026-11-27 : relecture croisée par codex — `croisee-bloquee/review/r.md`, verdict blocked.'
xref croisee-meme-modele active $'- 2026-11-26 : règle extraite du code par gpt-5 (openai).\n- 2026-11-27 : relecture croisée par Codex — `croisee-meme-modele/review/r.md`, verdict go.'
xref croisee-sans-extracteur active $'- 2026-11-27 : relecture croisée par codex — `croisee-sans-extracteur/review/r.md`, verdict go.'
xref croisee-preuve-absente active $'- 2026-11-26 : règle extraite du code par claude.\n- 2026-11-27 : relecture croisée par codex — `croisee-preuve-absente/review/absente.md`, verdict go avec réserves.'
xref croisee-contredit active $'- 2026-11-26 : règle extraite du code par claude.\n- 2026-11-27 : relecture croisée par codex — `croisee-contredit/review/r.md`, verdict go.'
xref croisee-sans-entete active $'- 2026-11-26 : règle extraite du code par claude.\n- 2026-11-27 : relecture croisée par codex — `croisee-sans-entete/review/r.md`, verdict go.'
ok_line() { printf -- '- 2026-11-26 : règle extraite du code par %s.\n- 2026-11-27 : relecture croisée par codex — `%s/review/r.md`, verdict go.' "$2" "$1"; }
xref croisee-apostrophes active "$(ok_line croisee-apostrophes 'OpenAI Codex')"
xref croisee-absolu active "$(printf -- '- 2026-11-26 : règle extraite du code par claude.\n- 2026-11-27 : relecture croisée par codex — `%s`, verdict go.' "$p/.docs/features/reference/c1-complet/review/r.md")"
xref croisee-remonte active $'- 2026-11-26 : règle extraite du code par claude.\n- 2026-11-27 : relecture croisée par codex — `croisee-remonte/review/../../c1-complet/review/r.md`, verdict go.'
xref c1-sans-bandeau active "$(ok_line c1-sans-bandeau claude)" 0 1
xref c1-sans-section active "$(ok_line c1-sans-section claude)" 1 0
xref c1-sans-les-deux active "$(ok_line c1-sans-les-deux claude)" 0 0
xref c1-complet active "$(ok_line c1-complet claude)"
xref croisee-lien-rapport active "$(ok_line croisee-lien-rapport claude)"
xref croisee-lien-dossier active "$(ok_line croisee-lien-dossier claude)"
xref croisee-lien-racine active $'- 2026-11-26 : règle extraite du code par claude.\n- 2026-11-27 : relecture croisée par codex — `.docs/features/reference/croisee-lien-racine/review/r.md`, verdict go.'
xref croisee-hors-dossier active $'- 2026-11-26 : règle extraite du code par claude.\n- 2026-11-27 : relecture croisée par codex — `autre-fiche/review/r.md`, verdict go.'
xref brouillon-non-relu draft $'- 2026-11-26 : règle extraite du code par claude.'
fiche reference/rapatriee-sans-signature.md reference rapatriee-sans-signature reference active "rapatriee sans signature" <<'EOF'
# Référence rapatriée

## Historique / décisions

- 2026-11-20 : recréée depuis un autre dépôt, relecture d'origine non reprise.
EOF

fiche core/contrat-technique.md core contrat-technique contract active "contrat technique lecture ecran" <<'EOF'
# Contrat technique

## Historique / décisions

- 2026-11-01 : création.
EOF

fiche core/contrat-metier.md core contrat-metier contract active "contrat metier plafond ecran" <<'EOF'
# Contrat métier

## Incohérences ouvertes

| ID | Nature | Fiche | Constat | Question |
|---|---|---|---|---|
| I1 | règle |  | écart | question ? |
EOF

# Scellement : chaque rapport @auto reçoit l'empreinte actuelle de sa fiche
# (dossier <id>/review/ → fiche <id>.md), comme `knowledge fingerprint`.
seal_reports() {
  local r id fp
  while IFS= read -r r; do
    id="$(basename "$(dirname "$(dirname "$r")")")"
    [[ -f "$p/.docs/features/reference/$id.md" ]] || continue
    fp="$(bash -c '. "$1"; knowledge_reference_fingerprint "$2"' _ "$p/.ai/scripts/_knowledge-review.sh" "$p/.docs/features/reference/$id.md")"
    sed -i.bak "s/^reference_sha256: @auto$/reference_sha256: $fp/" "$r" && rm -f "$r.bak"
  done < <(grep -rl '^reference_sha256: @auto$' "$p/.docs/features/reference" 2>/dev/null)
}
seal_reports
(cd "$p" && git init -q)
cd "$p"
. .ai/scripts/_knowledge-review.sh

utf8_loc=$(locale -a 2>/dev/null | awk 'tolower($0) ~ /^(c[._]|en_us[._])utf-?8$/ && !found {print; found=1}')
[[ -n "$utf8_loc" ]] || echo "  cas sauté : aucune locale UTF-8 installée, seule la locale C est exercée"
# --- Calcul depuis le corps, deux locales --------------------------------------
for loc in C ${utf8_loc:-}; do
  r="$(LC_ALL=$loc knowledge_reference_review_json .docs/features/reference/vente-seuil-plafond.md)"
  jq -e '.reviewed == false and .open_issues == 5
    and ([.issues[].id] == ["I1","I2","I3","I4","I5"])
    and .issues[0].uris == [] and .issues[1].uris == ["feature://back/ecran-plafond"]' <<<"$r" >/dev/null \
    || fail "référence non relue mal lue en locale $loc : $r"
  r="$(LC_ALL=$loc knowledge_reference_review_json .docs/features/reference/vente-seuil-relu.md)"
  jq -e '.reviewed == true and .reviewed_at == "2026-11-20" and .reviewed_by == "equipe-b"
    and .open_issues == 0' <<<"$r" >/dev/null \
    || fail "référence relue mal lue en locale $loc : $r"
done
# Une signature sans auteur ou sans preuve ne vaut pas relecture ; virgule
# et tiret long sont deux séparateurs valides.
sig() {
  printf -- '---\nid: s\n---\n\n## Historique / décisions\n\n%s\n' "$1" > "$tmp/sig.md"
  knowledge_reference_review_json "$tmp/sig.md"
}
for loc in C ${utf8_loc:-}; do
  export LC_ALL=$loc
  sig '- 2026-11-28 : règle relue par ' | jq -e '.review_present == false' >/dev/null || fail "$loc : signature vide acceptée"
  sig '- 2026-11-28 : règle relue par equipe-x' | jq -e '.review_present == false' >/dev/null || fail "$loc : signature sans preuve acceptée"
  sig '- 2026-11-28 : règle relue par equipe-x — .' | jq -e '.review_present == false' >/dev/null || fail "$loc : preuve réduite à un point acceptée"
  sig '- 2026-11-28 : règle relue par  — ticket 9.' | jq -e '.review_present == false' >/dev/null || fail "$loc : signature sans auteur acceptée"
  sig '- 2026-11-28 : règle relue par equipe-x — ticket 9.' | jq -e '.reviewed_by == "equipe-x"' >/dev/null || fail "$loc : signature avec tiret long refusée"
  sig '- 2026-11-28 : règle relue par equipe-y, décision écrite.' | jq -e '.reviewed_by == "equipe-y"' >/dev/null || fail "$loc : signature avec virgule refusée"
done
unset LC_ALL
knowledge_reference_review_json .docs/features/absente.md | jq -e '.reviewed == false and .open_issues == 0' >/dev/null \
  || fail "fiche absente : résultat attendu vide"

# --- Étiquette dans la recherche --------------------------------------------
out="$(bash .ai/scripts/features-search.sh --json --limit 10 -- plafond)"
jq -e '.[] | select(.id == "vente-seuil-plafond") | .review.reviewed == false and .review.open_issues == 5' <<<"$out" >/dev/null \
  || fail "features-search --json : review absent ou faux sur la référence"
jq -e '[.[] | select(.id == "ecran-plafond") | has("review")] == [false]' <<<"$out" >/dev/null \
  || fail "features-search --json : review posé sur une fiche de livrable"
jq -e 'all(.[]; has("_type") | not)' <<<"$out" >/dev/null || fail "champ interne _type exposé"
text="$(bash .ai/scripts/features-search.sh -- plafond)"
grep -q "relecture : non relue par le métier" <<<"$text" || fail "texte : étiquette non relue absente"
grep -q "incohérences ouvertes : 5 (I1, I2, I3, I4, I5)" <<<"$text" || fail "texte : nombre d'incohérences absent"
text="$(bash .ai/scripts/features-search.sh --limit 1 -- seuil relu)"
grep -q "relecture : relue le 2026-11-20 par equipe-b" <<<"$text" || fail "texte : relecture signée absente"
grep -q "incohérences ouvertes" <<<"$text" && fail "texte : incohérences annoncées sur une référence sans ligne"

# --- check-links : divergences inscrites périmées ----------------------------
links="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json)"
jq -e '[.[] | select(.problem == "stale_divergence") | {issue, uri, target_status}]
  == [{issue: "I3", uri: "feature://back/fiche-disparue", target_status: null},
      {issue: "I4", uri: "feature://back/fiche-close", target_status: "deprecated"}]' <<<"$links" >/dev/null \
  || fail "check-links : stale_divergence attendu sur I3 et I4 seulement : $links"
rc=0
text="$(bash .ai/scripts/knowledge.sh check-links --hub hub)" || rc=$?
[[ "$rc" -eq 0 ]] || fail "check-links non strict : code $rc"
grep -q "incohérence ouverte I3 : fiche citée absente" <<<"$text" || fail "check-links texte I3 : $text"
grep -q "incohérence ouverte I4 : fiche citée close (deprecated)" <<<"$text" || fail "check-links texte I4 : $text"
rc=0
bash .ai/scripts/knowledge.sh check-links --hub hub --strict >/dev/null || rc=$?
[[ "$rc" -eq 1 ]] || fail "check-links --strict : code $rc au lieu de 1"

# --- Blocs de code : accents graves et tildes, clôture compatible -------------
fence_case() {
  printf -- '---\nid: f\n---\n\n%s\n\n## Historique / décisions\n\n- 2026-11-20 : signatures ajoutées.\n' "$1" > "$tmp/fence.md"
  knowledge_reference_review_json "$tmp/fence.md"
}
for loc in C ${utf8_loc:-}; do
  export LC_ALL=$loc
  fence_case $'~~~markdown\n## Historique / décisions\n- 2026-11-28 : règle relue par exemple — preuve.\n~~~' \
    | jq -e '.review_present == false' >/dev/null || fail "$loc : relecture dans un bloc ~~~ acceptée"
  fence_case $'~~~\n```\n## Historique / décisions\n- 2026-11-28 : règle relue par exemple — preuve.\n~~~' \
    | jq -e '.review_present == false' >/dev/null || fail "$loc : clôture d'un autre caractère a fermé le bloc"
  fence_case $'````\n```\n## Historique / décisions\n- 2026-11-28 : règle relue par exemple — preuve.\n```\n````' \
    | jq -e '.review_present == false' >/dev/null || fail "$loc : clôture plus courte a fermé le bloc"
done
unset LC_ALL

# --- Relecture croisée, bandeau, état de relecture ----------------------------
x="$(knowledge_reference_review_json .docs/features/reference/vente-seuil-croisee.md)"
jq -e '.reviewed == false and .banner == true and .cross_reviewed == true
  and .cross_reviewed_by == "codex" and .cross_reviewed_at == "2026-11-27" and .rule_state == true
  and .cross_verdict == "go" and .extracted_by == "claude (sonnet)"
  and .cross_proof_path == "vente-seuil-croisee/review/2026-11-27-x.md"' <<<"$x" >/dev/null \
  || fail "relecture croisée mal lue : $x"
knowledge_reference_review_json .docs/features/core/contrat-technique.md | jq -e '.rule_state == false' >/dev/null \
  || fail "contrat technique vu comme porteur d'une règle"
knowledge_reference_review_json .docs/features/core/contrat-metier.md | jq -e '.rule_state == true and .open_issues == 1' >/dev/null \
  || fail "contrat métier avec incohérences non reconnu"

# --- Recherche : éligibilité et texte de la relecture croisée -----------------
out="$(bash .ai/scripts/features-search.sh --json --limit 10 -- contrat ecran plafond)"
jq -e '[.[] | select(.id == "contrat-technique") | has("review")] == [false]' <<<"$out" >/dev/null \
  || fail "recherche : review posé sur un contrat technique"
jq -e '[.[] | select(.id == "contrat-metier") | .review.open_issues] == [1]' <<<"$out" >/dev/null \
  || fail "recherche : review absent sur un contrat métier"
text="$(bash .ai/scripts/features-search.sh --limit 1 -- seuil croisee vendeur)"
grep -q "non relue par le métier (règle décrite d'après le code) ; relecture croisée par codex le 2026-11-27" <<<"$text" \
  || fail "texte : relecture croisée absente : $text"
text="$(bash .ai/scripts/features-search.sh -- plafond revente vendeur)"
grep -q "sans relecture croisée" <<<"$text" || fail "texte : absence de relecture croisée non dite"

# --- check-links : référence publiée non relue sans relecture croisée ---------
bash .ai/scripts/knowledge.sh check-links --hub hub --json \
  | jq -e '[.[] | select(.relation == "review")] == []' >/dev/null \
  || fail "check-links sans --reviews : problèmes de relecture signalés"
links="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews)"
got="$(jq -c '[.[] | select(.relation == "review") | {feature, problem}] | sort_by(.feature, .problem)' <<<"$links")"
want='[{"feature":"core/contrat-metier","problem":"banner_missing"},
 {"feature":"core/contrat-metier","problem":"cross_review_missing"},
 {"feature":"core/contrat-metier","problem":"unreviewed_reference"},
 {"feature":"reference/c1-sans-bandeau","problem":"banner_missing"},
 {"feature":"reference/c1-sans-les-deux","problem":"banner_missing"},
 {"feature":"reference/c1-sans-les-deux","problem":"issues_section_missing"},
 {"feature":"reference/c1-sans-section","problem":"issues_section_missing"},
 {"feature":"reference/croisee-absolu","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-apostrophes","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-bloquee","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-contredit","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-hors-dossier","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-lien-dossier","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-lien-racine","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-lien-rapport","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-meme-modele","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-preuve-absente","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-remonte","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-sans-entete","problem":"cross_review_invalid"},
 {"feature":"reference/croisee-sans-extracteur","problem":"cross_review_invalid"},
 {"feature":"reference/rapatriee-sans-signature","problem":"banner_missing"},
 {"feature":"reference/rapatriee-sans-signature","problem":"cross_review_missing"},
 {"feature":"reference/rapatriee-sans-signature","problem":"issues_section_missing"},
 {"feature":"reference/rapatriee-sans-signature","problem":"unreviewed_reference"},
 {"feature":"reference/vente-seuil-croisee","problem":"issues_section_missing"},
 {"feature":"reference/vente-seuil-plafond","problem":"cross_review_missing"}]'
[[ "$got" == "$(jq -c 'sort_by(.feature, .problem)' <<<"$want")" ]] || fail "check-links --reviews : $got"
detail_of() { jq -r --arg f "reference/$1" '[.[] | select(.feature == $f) | .detail] | first // ""' <<<"$links"; }
[[ "$(detail_of croisee-preuve-absente)" == "rapport cité introuvable : croisee-preuve-absente/review/absente.md" ]] || fail "détail : preuve absente"
[[ "$(detail_of croisee-bloquee)" == verdict* ]] || fail "détail : verdict bloquant"
[[ "$(detail_of croisee-contredit)" == "la ligne d'historique n'annonce pas le verdict du rapport" ]] || fail "détail : ligne contredite"
[[ "$(detail_of croisee-sans-entete)" == "rapport sans en-tête reviewer: et verdict:" ]] || fail "détail : sans en-tête"
[[ "$(detail_of croisee-hors-dossier)" == "rapport hors du dossier <id>/review/ de la fiche" ]] || fail "détail : hors dossier"
[[ "$(detail_of croisee-meme-modele)" == "relecteur du même fournisseur que le modèle extracteur" ]] || fail "détail : même fournisseur (codex et gpt-5)"
[[ "$(detail_of croisee-apostrophes)" == "relecteur du même fournisseur que le modèle extracteur" ]] || fail "détail : relecteur entre apostrophes"
[[ "$(detail_of croisee-absolu)" == "rapport hors du dossier <id>/review/ de la fiche" ]] || fail "détail : chemin absolu"
[[ "$(detail_of croisee-remonte)" == "rapport hors du dossier <id>/review/ de la fiche" ]] || fail "détail : chemin avec .."
for f in croisee-lien-rapport croisee-lien-dossier croisee-lien-racine; do
  [[ "$(detail_of "$f")" == "rapport hors du dossier <id>/review/ de la fiche" ]] || fail "détail : lien symbolique ($f)"
done
jq -e '[.[] | select(.feature == "reference/c1-complet")] == []' <<<"$links" >/dev/null || fail "publication complète signalée à tort"
rc=0
bash .ai/scripts/knowledge.sh check-links --hub hub --reviews >/dev/null || rc=$?
# Sans --strict ni --gate, les problèmes de relecture sont informatifs.
[[ "$rc" -eq 0 ]] || fail "check-links --reviews non strict : code $rc"
# Gate : bloquante par défaut, informative seulement avec reviews_strict: false.
rc=0
bash .ai/scripts/knowledge.sh check-links --hub hub --gate --reviews >/dev/null || rc=$?
[[ "$rc" -eq 1 ]] || fail "check-links --gate --reviews : code $rc au lieu de 1 (bloquant par défaut)"
rc=0
AI_CONTEXT_KNOWLEDGE_REVIEWS_STRICT=false bash .ai/scripts/knowledge.sh check-links --hub hub --gate --reviews >/dev/null || rc=$?
[[ "$rc" -eq 0 ]] || fail "check-links --gate --reviews avec reviews_strict=false : code $rc"
# Lecteur absent : erreur explicite, jamais un silence.
mv .ai/scripts/_knowledge-review.sh "$tmp/lecteur.sh"
rc=0
err="$(bash .ai/scripts/knowledge.sh check-links --hub hub --reviews 2>&1 >/dev/null)" || rc=$?
mv "$tmp/lecteur.sh" .ai/scripts/_knowledge-review.sh
[[ "$rc" -ne 0 && "$err" == *"lecteur de relecture absent"* ]] || fail "lecteur absent : code $rc, $err"

# Échec fermé : lecteur absent ou en erreur, en modes normal, --strict et --gate.
mv .ai/scripts/_knowledge-review.sh "$tmp/lecteur.sh"
for mode in --strict --gate; do
  rc=0
  bash .ai/scripts/knowledge.sh check-links --hub hub --reviews "$mode" >/dev/null 2>&1 || rc=$?
  [[ "$rc" -ne 0 ]] || fail "lecteur absent en $mode : succès silencieux"
done
printf '%s\n' 'knowledge_reference_review_json() { return 1; }' > .ai/scripts/_knowledge-review.sh
links="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews)"
jq -e '[.[] | select(.problem == "review_unavailable")] | length > 0' <<<"$links" >/dev/null \
  || fail "lecteur en erreur : review_unavailable absent"
jq -e '[.[] | select(.relation == "review" and .problem != "review_unavailable")] == []' <<<"$links" >/dev/null \
  || fail "lecteur en erreur : autres problèmes inventés"
for mode in "" --strict --gate; do
  rc=0
  bash .ai/scripts/knowledge.sh check-links --hub hub --reviews $mode >/dev/null 2>&1 || rc=$?
  if [[ -z "$mode" ]]; then want_rc=0; else want_rc=1; fi
  [[ "$rc" -eq "$want_rc" ]] || fail "lecteur en erreur, mode '${mode:-normal}' : code $rc au lieu de $want_rc"
done
mv "$tmp/lecteur.sh" .ai/scripts/_knowledge-review.sh
# Fiche illisible : jamais lue comme « non relue », toujours review_unavailable.
chmod 000 .docs/features/reference/c1-complet.md
if [[ -r .docs/features/reference/c1-complet.md ]]; then
  chmod 644 .docs/features/reference/c1-complet.md
  echo "  cas sauté : fiche encore lisible après chmod 000 (exécution en superutilisateur)"
else
  rr="$(bash -c '. .ai/scripts/_knowledge-review.sh; knowledge_reference_review_json .docs/features/reference/c1-complet.md' 2>/dev/null)" && rrc=0 || rrc=$?
  chmod 644 .docs/features/reference/c1-complet.md
  [[ "$rrc" -ne 0 && -z "$rr" ]] || fail "fiche illisible : le lecteur n'échoue pas ($rrc, $rr)"
fi
# Contrat des codes retour du lecteur : absent → 0 et JSON vide ; erreur
# d'analyse (awk) ou de jq → 1 et aucune sortie.
rr="$(bash -c '. .ai/scripts/_knowledge-review.sh; knowledge_reference_review_json .docs/features/reference/absente.md')" && rrc=0 || rrc=$?
[[ "$rrc" -eq 0 ]] && jq -e '.reviewed == false and .rule_state == false' <<<"$rr" >/dev/null \
  || fail "fiche absente : code $rrc, $rr"
rr="$(bash -c '. .ai/scripts/_knowledge-review.sh; KNOWLEDGE_REVIEW_AWK="{"; knowledge_reference_review_json .docs/features/reference/c1-complet.md' 2>/dev/null)" && rrc=0 || rrc=$?
[[ "$rrc" -ne 0 && -z "$rr" ]] || fail "erreur d'analyse : code $rrc, sortie « $rr »"
mkdir -p "$tmp/jq-ko"; printf '#!/bin/sh\nexit 3\n' > "$tmp/jq-ko/jq"; chmod +x "$tmp/jq-ko/jq"
rr="$(PATH="$tmp/jq-ko:$PATH" bash -c '. .ai/scripts/_knowledge-review.sh; knowledge_reference_review_json .docs/features/reference/c1-complet.md' 2>/dev/null)" && rrc=0 || rrc=$?
[[ "$rrc" -ne 0 && -z "$rr" ]] || fail "erreur de jq : code $rrc, sortie « $rr »"
# Même cas par la commande publique : l'index des fiches ne se construit pas
# (une fiche illisible arrête build-feature-index), donc check-links --reviews
# échoue fermé dans les trois modes, message explicite, sans rien publier ;
# review_unavailable reste le motif d'un lecteur en erreur (ci-dessus).
chmod 000 .docs/features/reference/c1-complet.md
if [[ -r .docs/features/reference/c1-complet.md ]]; then
  chmod 644 .docs/features/reference/c1-complet.md
  echo "  cas sauté : fiche encore lisible après chmod 000 (exécution en superutilisateur)"
else
  for mode in "" --strict --gate; do
    rc=0
    err="$(bash .ai/scripts/knowledge.sh check-links --hub hub --reviews $mode 2>&1 >/dev/null)" || rc=$?
    if [[ "$rc" -eq 0 || "$err" != *"index des fiches indisponible"* ]]; then
      chmod 644 .docs/features/reference/c1-complet.md
      fail "fiche illisible, mode '${mode:-normal}' : code $rc, $err"
    fi
  done
  out="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews 2>/dev/null)" && rc=0 || rc=$?
  chmod 644 .docs/features/reference/c1-complet.md
  [[ "$rc" -ne 0 ]] || fail "fiche illisible : check-links --json réussit ($out)"
fi
text="$(bash .ai/scripts/features-search.sh --limit 1 -- rapatriee sans signature)"
grep -q "relecture : non relue par le métier ; sans relecture croisée" <<<"$text" \
  || fail "texte : une référence sans bandeau est dite décrite d'après le code : $text"

# --- B1 : variantes de noms rattachées à leur fournisseur ---------------------
prov() { bash -c '. .ai/scripts/_knowledge-review.sh; knowledge_review_provider "$1"' _ "$1"; }
for pair in "gpt5 codex" "claude-3-5-sonnet anthropic" "gemini-2-5-pro google" "Claude-Opus-4 sonnet" "o3-mini chatgpt"; do
  set -- $pair
  [[ "$(prov "$1")" == "$(prov "$2")" ]] || fail "fournisseur : $1 ($(prov "$1")) et $2 ($(prov "$2")) devraient se confondre"
done
[[ "$(prov codex)" != "$(prov claude-3-5-sonnet)" ]] || fail "fournisseur : codex et claude confondus"
[[ "$(prov gemini-2-5-pro)" != "$(prov gpt5)" ]] || fail "fournisseur : gemini et gpt confondus"

rev() { seal_reports; bash -c '. .ai/scripts/_knowledge-review.sh; knowledge_reference_review_json "$1"' _ ".docs/features/reference/$1.md"; }
# Extraction par gpt5, relecture par codex : même fournisseur.
report croisee-gpt5 r.md codex go
xref croisee-gpt5 active "$(ok_line croisee-gpt5 gpt5)"
[[ "$(rev croisee-gpt5 | jq -r .cross_review_problem)" == meme_modele ]] || fail "gpt5 relu par codex accepté : $(rev croisee-gpt5)"

# --- M1 : relecteur de la ligne et de l'en-tête du même fournisseur ------------
report croisee-ligne-codex r.md claude go
xref croisee-ligne-codex active "$(ok_line croisee-ligne-codex gemini)"
[[ "$(rev croisee-ligne-codex | jq -r .cross_review_problem)" == relecteur_contredit ]] \
  || fail "ligne codex, rapport claude : $(rev croisee-ligne-codex)"
report croisee-ligne-claude r.md codex go
xref croisee-ligne-claude active $'- 2026-11-26 : règle extraite du code par gemini.\n- 2026-11-27 : relecture croisée par claude — `croisee-ligne-claude/review/r.md`, verdict go.'
[[ "$(rev croisee-ligne-claude | jq -r .cross_review_problem)" == relecteur_contredit ]] \
  || fail "ligne claude, rapport codex : $(rev croisee-ligne-claude)"
report croisee-libelles r.md "gpt-5.6-sol" go
xref croisee-libelles active $'- 2026-11-26 : règle extraite du code par claude.\n- 2026-11-27 : relecture croisée par OpenAI Codex — `croisee-libelles/review/r.md`, verdict go.'
rev croisee-libelles | jq -e '.cross_reviewed and .cross_review_problem == null' >/dev/null \
  || fail "libellés différents du même fournisseur refusés : $(rev croisee-libelles)"

# --- B2 : seul ce qui est visible une fois rendu compte -----------------------
fiche reference/cachee-commentaire.md reference cachee-commentaire reference active "cachee commentaire" <<'EOF2'
# Référence cachée

<!--
## Incohérences ouvertes

| ID | Nature | Fiche | Constat | Question |
|---|---|---|---|---|
| I1 | règle |  | x | y |
-->

## Historique / décisions

<!-- - 2026-11-29 : règle relue par equipe — décision écrite -->
- 2026-11-28 : création. <!-- - 2026-11-29 : règle relue par equipe — en ligne -->
EOF2
rev cachee-commentaire | jq -e '.review_present == false and .issues_section == false and .open_issues == 0' >/dev/null \
  || fail "commentaire HTML compté : $(rev cachee-commentaire)"
fiche reference/cachee-indentee.md reference cachee-indentee reference active "cachee indentee" <<'EOF2'
Exemple :

    > Règle décrite d'après le code, non relue par le métier.

    ## Incohérences ouvertes

# Référence

## Historique / décisions

    - 2026-11-29 : règle relue par equipe — décision écrite
EOF2
rev cachee-indentee | jq -e '.banner == false and .issues_section == false and .review_present == false' >/dev/null \
  || fail "bloc indenté compté : $(rev cachee-indentee)"
fiche reference/visible.md reference visible reference active "visible" <<'EOF2'
<!-- note de rédaction -->
> Règle décrite d'après le code, non relue par le métier.

# Référence

## Incohérences ouvertes

| ID | Nature | Fiche | Constat | Question |
|---|---|---|---|---|
| I1 | règle |  | x <!-- précision --> | y |

## Historique / décisions

- 2026-11-29 : règle relue par equipe — décision écrite
EOF2
rev visible | jq -e '.banner and .issues_section and .open_issues == 1 and .review_present' >/dev/null \
  || fail "variantes visibles refusées : $(rev visible)"

# --- B1 : une signature métier ne vaut que par un rapport de vérification ----
signee() {
  # signee <id> <preuve de la signature> : référence signée, sans bandeau.
  fiche "reference/$1.md" reference "$1" reference active "$1 signee" <<EOF2
# $1

Révision du code lue : r1

## Historique / décisions

- 2026-11-26 : règle extraite du code par claude.
- 2026-11-29 : règle relue par metier-ventes — $2
EOF2
}
signee signee-libre "OK, vu en réunion."
[[ "$(rev signee-libre | jq -r '[.review_present, .reviewed, .review_problem] | @tsv')" == $'true\tfalse\tpreuve_absente' ]] \
  || fail "signature à preuve libre acceptée : $(rev signee-libre)"
report signee-rapport r.md codex go
signee signee-rapport 'rapport `signee-rapport/review/r.md`.'
rev signee-rapport | jq -e '.reviewed and .review_problem == null and .reviewed_by == "metier-ventes"' >/dev/null \
  || fail "signature citant un rapport valide refusée : $(rev signee-rapport)"
report signee-meme r.md "claude-3-5-sonnet" go
signee signee-meme 'rapport `signee-meme/review/r.md`.'
[[ "$(rev signee-meme | jq -r .review_problem)" == meme_modele ]] || fail "signature vérifiée par l'extracteur acceptée : $(rev signee-meme)"
links="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews)"
jq -e '[.[] | select(.feature == "reference/signee-libre") | .problem] | sort
  == ["banner_missing","cross_review_missing","issues_section_missing","review_invalid","unreviewed_reference"]' <<<"$links" >/dev/null \
  || fail "check-links : signature libre : $(jq -c '[.[] | select(.feature == "reference/signee-libre")]' <<<"$links")"
jq -e '[.[] | select(.feature == "reference/signee-rapport")] == []' <<<"$links" >/dev/null \
  || fail "check-links : signature valide signalée"
text="$(bash .ai/scripts/knowledge.sh check-links --hub hub --reviews)"
grep -q "signature métier sans rapport de vérification valide : rapport cité introuvable" <<<"$text" \
  || fail "check-links texte : review_invalid : $text"

# --- B2 : rapport lié à la révision, à la production et à l'empreinte ----------
report rev-absente r.md codex go "" identique
xref rev-absente active "$(ok_line rev-absente claude)"
[[ "$(rev rev-absente | jq -r .cross_review_problem)" == revision_absente ]] || fail "rapport sans révision : $(rev rev-absente)"
report rev-autre r.md codex go r2 identique
xref rev-autre active "$(ok_line rev-autre claude)"
[[ "$(rev rev-autre | jq -r .cross_review_problem)" == revision_differente ]] || fail "rapport d'une autre révision : $(rev rev-autre)"
report prod-non r.md codex go r1 "à vérifier"
xref prod-non active "$(ok_line prod-non claude)"
[[ "$(rev prod-non | jq -r .cross_review_problem)" == production_non_comparee ]] || fail "production non comparée : $(rev prod-non)"
report perimee r.md codex go
xref perimee active "$(ok_line perimee claude)"
rev perimee | jq -e '.cross_reviewed' >/dev/null || fail "rapport scellé refusé : $(rev perimee)"
printf '\n## Exceptions\n\nAucune.\n' >> .docs/features/reference/perimee.md
[[ "$(rev perimee | jq -r .cross_review_problem)" == empreinte_differente ]] || fail "rapport réutilisé après modification : $(rev perimee)"
# Hors empreinte : historique, incohérences ouvertes, bandeau, frontmatter.
report stable r.md codex go
xref stable active "$(ok_line stable claude)"
rev stable | jq -e '.cross_reviewed' >/dev/null || fail "stable : rapport scellé refusé"
awk '{ print }
  $0 == "status: active" { print "note: x" }
  /^\|---\|---\|---\|---\|---\|$/ { print "| I9 | copie | `feature://back/ecran-plafond` l.1 | x | y |" }' \
  .docs/features/reference/stable.md > "$tmp/stable.md" && mv "$tmp/stable.md" .docs/features/reference/stable.md
grep -q '^note: x$' .docs/features/reference/stable.md || fail "stable : frontmatter non modifié"
printf -- '- 2026-11-30 : signatures ajoutées.\n' >> .docs/features/reference/stable.md
rev stable | jq -e '.cross_reviewed and .open_issues == 1' >/dev/null || fail "stable : empreinte changée hors règle : $(rev stable)"
# Commande fingerprint : lignes d'en-tête à recopier.
out="$(bash .ai/scripts/knowledge.sh fingerprint .docs/features/reference/stable.md)"
[[ "$out" == "reference_sha256: $(bash -c '. .ai/scripts/_knowledge-review.sh; knowledge_reference_fingerprint .docs/features/reference/stable.md')"$'\nrevision: r1' ]] \
  || fail "knowledge fingerprint : $out"
rc=0; bash .ai/scripts/knowledge.sh fingerprint .docs/features/reference/rapatriee-sans-signature.md >/dev/null 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] || fail "knowledge fingerprint sans révision déclarée : succès"

# --- S2 : une clôture indentée de quatre espaces n'ouvre pas de bloc ----------
fiche reference/cloture-indentee.md reference cloture-indentee reference active "cloture indentee" <<'EOF2'
# Référence

    ```

## Incohérences ouvertes

| ID | Nature | Fiche | Constat | Question |
|---|---|---|---|---|

## Historique / décisions

- 2026-11-29 : règle relue par equipe — décision écrite.
EOF2
rev cloture-indentee | jq -e '.issues_section and .review_present' >/dev/null \
  || fail "clôture indentée : contenu visible ignoré : $(rev cloture-indentee)"

# --- S1 : recherche, lecteur absent ou en erreur : état inconnu affiché --------
mv .ai/scripts/_knowledge-review.sh "$tmp/lecteur.sh"
out="$(bash .ai/scripts/features-search.sh --json --limit 10 -- plafond)"
text="$(bash .ai/scripts/features-search.sh -- plafond)"
mv "$tmp/lecteur.sh" .ai/scripts/_knowledge-review.sh
jq -e '[.[] | select(.id == "vente-seuil-plafond") | .review.unavailable] == [true]' <<<"$out" >/dev/null \
  || fail "recherche, lecteur absent : état inconnu non signalé : $out"
grep -q "relecture : état inconnu" <<<"$text" || fail "recherche texte, lecteur absent : $text"
cp .ai/scripts/_knowledge-review.sh "$tmp/lecteur.sh"
printf '%s\n' 'knowledge_reference_review_json() { return 1; }' > .ai/scripts/_knowledge-review.sh
out="$(bash .ai/scripts/features-search.sh --json --limit 10 -- plafond)"
mv "$tmp/lecteur.sh" .ai/scripts/_knowledge-review.sh
jq -e '[.[] | select(.id == "vente-seuil-plafond") | .review.unavailable] == [true]' <<<"$out" >/dev/null \
  || fail "recherche, lecteur en erreur : état inconnu non signalé : $out"

# --- P18 : une signature exige aussi un extracteur déclaré ----------------------
report signee-sans-extracteur r.md codex go
fiche reference/signee-sans-extracteur.md reference signee-sans-extracteur reference active "signee sans extracteur" <<'EOF2'
# Signée sans extracteur

Révision du code lue : r1

## Historique / décisions

- 2026-11-29 : règle relue par metier — rapport `signee-sans-extracteur/review/r.md`.
EOF2
[[ "$(rev signee-sans-extracteur | jq -r .review_problem)" == extracteur_inconnu ]] \
  || fail "signature sans extracteur acceptée : $(rev signee-sans-extracteur)"

# --- B4 : l'extraction la plus récente en date fait foi ; ambiguïté refusée ----
report ordre-extraction r.md codex go
xref ordre-extraction active $'- 2026-11-29 : règle extraite du code par codex.\n- 2026-11-28 : règle extraite du code par claude.\n- 2026-11-30 : relecture croisée par codex — `ordre-extraction/review/r.md`, verdict go.'
rev ordre-extraction | jq -e '.extracted_by == "codex" and .cross_review_problem == "meme_modele"' >/dev/null \
  || fail "extraction plus ancienne écrite en dernier retenue : $(rev ordre-extraction)"
report extraction-ambigue r.md codex go
xref extraction-ambigue active $'- 2026-11-28 : règle extraite du code par claude.\n- 2026-11-28 : règle extraite du code par gemini.\n- 2026-11-30 : relecture croisée par codex — `extraction-ambigue/review/r.md`, verdict go.'
[[ "$(rev extraction-ambigue | jq -r .cross_review_problem)" == extracteur_ambigu ]] \
  || fail "provenance ambiguë acceptée : $(rev extraction-ambigue)"

# --- B3 : un écart avec la production nomme une incohérence ouverte ------------
report prod-ecart-sans r.md codex go r1 différente
xref prod-ecart-sans active "$(ok_line prod-ecart-sans claude)"
[[ "$(rev prod-ecart-sans | jq -r .cross_review_problem)" == production_ecart_absent ]] \
  || fail "production différente sans incohérence acceptée : $(rev prod-ecart-sans)"
report prod-ecart-autre r.md codex go r1 différente
awk '{ print } /^production: différente$/ { print "production_incoherence: I7" }' .docs/features/reference/prod-ecart-autre/review/r.md > "$tmp/r.md" \
  && mv "$tmp/r.md" .docs/features/reference/prod-ecart-autre/review/r.md
xref prod-ecart-autre active "$(ok_line prod-ecart-autre claude)"
[[ "$(rev prod-ecart-autre | jq -r .cross_review_problem)" == production_ecart_absent ]] \
  || fail "production différente avec incohérence inexistante acceptée : $(rev prod-ecart-autre)"
report prod-ecart-ok r.md codex go r1 différente
awk '{ print } /^production: différente$/ { print "production_incoherence: I1" }' .docs/features/reference/prod-ecart-ok/review/r.md > "$tmp/r.md" \
  && mv "$tmp/r.md" .docs/features/reference/prod-ecart-ok/review/r.md
xref prod-ecart-ok active "$(ok_line prod-ecart-ok claude)"
awk '{ print } /^\|---\|---\|---\|---\|---\|$/ { print "| I1 | règle |  | la production compte deux ans | lequel ? |" }' \
  .docs/features/reference/prod-ecart-ok.md > "$tmp/f.md" && mv "$tmp/f.md" .docs/features/reference/prod-ecart-ok.md
rev prod-ecart-ok | jq -e '.cross_reviewed and .open_issues == 1' >/dev/null \
  || fail "production différente avec incohérence nommée refusée : $(rev prod-ecart-ok)"

# --- P19 : un rapport réduit à son en-tête ne prouve rien ----------------------
report rapport-vide r.md codex go
xref rapport-vide active "$(ok_line rapport-vide claude)"
awk 'NR == 1 || h < 2 { print } /^---$/ { h++ }' .docs/features/reference/rapport-vide/review/r.md > "$tmp/r.md" \
  && mv "$tmp/r.md" .docs/features/reference/rapport-vide/review/r.md
[[ "$(rev rapport-vide | jq -r .cross_review_problem)" == rapport_sans_elements ]] \
  || fail "rapport sans éléments vérifiés accepté : $(rev rapport-vide)"
report rapport-sans-source r.md codex go
xref rapport-sans-source active "$(ok_line rapport-sans-source claude)"
sed -i.bak 's/`src\/regle.sql:12`/le code est conforme/' .docs/features/reference/rapport-sans-source/review/r.md && rm -f .docs/features/reference/rapport-sans-source/review/r.md.bak
[[ "$(rev rapport-sans-source | jq -r .cross_review_problem)" == rapport_sans_elements ]] \
  || fail "rapport sans source de code acceptée : $(rev rapport-sans-source)"

# --- P20 : recherche, lecteur absent : état inconnu aussi sur un contrat ------
mv .ai/scripts/_knowledge-review.sh "$tmp/lecteur.sh"
out="$(bash .ai/scripts/features-search.sh --json --limit 20 -- contrat metier plafond ecran)"
mv "$tmp/lecteur.sh" .ai/scripts/_knowledge-review.sh
jq -e '[.[] | select(.id == "contrat-metier") | .review.unavailable] == [true]' <<<"$out" >/dev/null \
  || fail "recherche, lecteur absent : contrat sans état inconnu : $(jq -c '[.[] | {id, review}]' <<<"$out")"

# --- S4 : check-links ordinaire, lecteur absent : incohérences non contrôlées --
mv .ai/scripts/_knowledge-review.sh "$tmp/lecteur.sh"
links="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json)"
rc=0; bash .ai/scripts/knowledge.sh check-links --hub hub --strict >/dev/null 2>&1 || rc=$?
mv "$tmp/lecteur.sh" .ai/scripts/_knowledge-review.sh
jq -e '[.[] | select(.problem == "divergences_unavailable")] | length > 0' <<<"$links" >/dev/null \
  || fail "check-links, lecteur absent : silence sur les incohérences"
[[ "$rc" -eq 1 ]] || fail "check-links --strict, lecteur absent : code $rc"
cp .ai/scripts/_knowledge-review.sh "$tmp/lecteur.sh"
printf '%s\n' 'knowledge_reference_review_json() { return 1; }' > .ai/scripts/_knowledge-review.sh
links="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json)"
mv "$tmp/lecteur.sh" .ai/scripts/_knowledge-review.sh
jq -e '[.[] | select(.problem == "divergences_unavailable")] | length > 0' <<<"$links" >/dev/null \
  || fail "check-links, lecteur en erreur : silence sur les incohérences"

echo "✓ test-knowledge-reference-review"
