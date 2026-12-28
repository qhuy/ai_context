#!/bin/bash
# Contrat _read_yaml_scalar (_lib.sh) : une valeur entre guillemets est lue
# jusqu'au guillemet fermant (`#` préservé) ; un commentaire n'est retiré qu'après
# un espace hors guillemets ; les lecteurs existants (features.vcs_tracked, valeurs
# nues ou entre guillemets, avec commentaire) lisent exactement ce qu'ils lisaient.

set -euo pipefail

cd "$(dirname "$0")/../.."
LIB="$PWD/.ai/scripts/_lib.sh"

fails=0
check() {
  local label="$1" expected="$2" actual="$3"
  if [ "$actual" = "$expected" ]; then
    echo "  ✓ $label"
  else
    echo "  ✗ $label"
    echo "      attendu : $expected"
    echo "      obtenu  : $actual"
    fails=$((fails + 1))
  fi
}

tmp="$(mktemp -d /tmp/aic-yaml-scalar-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT
# shellcheck source=/dev/null
. "$LIB"

# Ancienne implémentation, figée telle qu'avant la correction : sert de témoin
# de non-régression pour les valeurs que lisaient les lecteurs existants.
old_read() {
  local section="$1" key="$2" config_file="$3"
  awk -v section="$section" -v key="$key" '
    $0 ~ ("^" section ":[[:space:]]*$") { in_sec=1; next }
    in_sec && /^[^[:space:]#]/ { in_sec=0 }
    in_sec && $0 ~ ("^[[:space:]]+" key ":") {
      line=$0
      sub("^[[:space:]]+" key ":[[:space:]]*", "", line)
      sub(/[[:space:]]*#.*$/, "", line)
      gsub(/[[:space:]]+$/, "", line)
      gsub(/^["'\'']|["'\'']$/, "", line)
      if (length(line) > 0) { print line; exit }
    }
  ' "$config_file"
}

read_value() {
  # read_value <ligne YAML après `  k:`>
  printf 'sec:\n  k: %s\n  autre: z\n' "$1" > "$tmp/c.yml"
  _read_yaml_scalar sec k "$tmp/c.yml"
}

# --- Le défaut corrigé ---------------------------------------------------------------
check "guillemets simples : # interne préservé" "true x#y; false" "$(read_value "'true x#y; false'")"
check "guillemets doubles : # interne préservé" "echo a # b" "$(read_value '"echo a # b"')"
check "guillemets simples + commentaire final" "make test" "$(read_value "'make test'   # lance la suite")"
check "guillemets doubles + commentaire final" "make test" "$(read_value '"make test" # lance la suite')"
check "guillemet simple échappé par doublement" "it's ok" "$(read_value "'it''s ok'")"
check "guillemets doubles : \\\" déséchappé" 'dit "oui"' "$(read_value '"dit \"oui\""')"
check "guillemets doubles : guillemet simple interne" "a'b" "$(read_value '"a'"'"'b"')"
check "guillemets internes préservés dans une valeur simple" 'dotnet test --filter "a b"' "$(read_value "'dotnet test --filter \"a b\"'")"
check "valeur nue : # sans espace conservé" "a#b" "$(read_value 'a#b')"
check "valeur nue : commentaire après espace retiré" "a" "$(read_value 'a # note')"
check "valeur qui commence par # : commentaire, donc vide" "" "$(read_value '# rien')"
check "valeur vide" "" "$(read_value '')"
check "guillemets vides" "" "$(read_value "''")"

# --- Lecteurs existants identiques ---------------------------------------------------------
identiques=0
for v in 'false' 'true' '"false"' "'false'" 'false # commentaire' '"false"  # commentaire' "'true' # c" 'no' 'False' '0' '' 'valeur' '"valeur"' 'a b c' '"a b c"' '  espace-avant' 'x   '; do
  printf 'features:\n  vcs_tracked: %s\n  suite: 1\nautre:\n  vcs_tracked: ignore\n' "$v" > "$tmp/c.yml"
  ancien="$(old_read features vcs_tracked "$tmp/c.yml")"
  nouveau="$(_read_yaml_scalar features vcs_tracked "$tmp/c.yml")"
  if [ "$ancien" != "$nouveau" ]; then
    echo "  ✗ lecteur existant divergent pour [$v] : ancien=[$ancien] nouveau=[$nouveau]"
    fails=$((fails + 1))
  else
    identiques=$((identiques + 1))
  fi
done
echo "  ✓ $identiques valeurs : lecture identique à l'ancienne implémentation"

# --- Portée de la section, clé absente, fichier absent -----------------------------------------
printf 'a:\n  k: dans-a\nb:\n  k: dans-b\n' > "$tmp/c.yml"
check "section ciblée" "dans-b" "$(_read_yaml_scalar b k "$tmp/c.yml")"
check "clé absente" "" "$(_read_yaml_scalar b zzz "$tmp/c.yml")"
check "fichier absent" "" "$(_read_yaml_scalar b k "$tmp/absent.yml")"

# --- Lecteur réel : features_vcs_tracked et quality.full_test_cmd ----------------------------------
mkdir -p "$tmp/p/.ai/project"
(
  cd "$tmp/p"
  printf 'features:\n  vcs_tracked: "false"  # hors VCS\n' > .ai/project/config.yml
  if features_vcs_tracked; then echo "suivi"; else echo "hors-vcs"; fi
) > "$tmp/vcs.out"
check "features_vcs_tracked lit une valeur entre guillemets avec commentaire" "hors-vcs" "$(cat "$tmp/vcs.out")"
printf "quality:\n  full_test_cmd: 'true x#y; false'\n" > "$tmp/c.yml"
check "quality.full_test_cmd avec # interne" "true x#y; false" "$(_read_yaml_scalar quality full_test_cmd "$tmp/c.yml")"

# Section et clé suivies d'un commentaire ; liste et fiche avec commentaires.
printf 'review: # politique\n  trivial_max_lines: 12 # lignes\n  risky_paths: # globs\n    # note seule\n    - "a/**" # a\n    - b.sh # b\n    - '"'"'c d # reste'"'"'\nautre:\n  x: 1\n' > "$tmp/r.yml"
check "section commentée : valeur lue sans son commentaire" "12" "$(_read_yaml_scalar review trivial_max_lines "$tmp/r.yml")"
check "section commentée : clé détectée" "oui" "$(_config_file_has_key "$tmp/r.yml" review trivial_max_lines && echo oui || echo non)"
check "liste commentée : éléments sans commentaire, commentaire seul ignoré" "a/**|b.sh|c d # reste" "$(_read_yaml_list review risky_paths "$tmp/r.yml" | paste -sd'|' -)"
printf -- '---\nid: f\ndoc:\n  requires:\n    api_contract: true # c\n    auth: "false" # c\n    data: maybe\n    rollout: true#x\n    ux:\n---\n# t\n' > "$tmp/f.md"
check "doc.requires : true # commentaire" "true" "$(feature_doc_requires "$tmp/f.md" api_contract)"
check "doc.requires : guillemets et commentaire" "false" "$(feature_doc_requires "$tmp/f.md" auth)"
check "doc.requires : valeur non reconnue rendue telle quelle" "maybe" "$(feature_doc_requires "$tmp/f.md" data)"
check "doc.requires : commentaire collé non retiré" "true#x" "$(feature_doc_requires "$tmp/f.md" rollout)"
check "doc.requires : présent sans valeur" "?" "$(feature_doc_requires "$tmp/f.md" ux)"
check "doc.requires : absent" "" "$(feature_doc_requires "$tmp/f.md" observability)"

# --- Lecteur de configuration : trois issues ----------------------------------------------------
# Valeur trouvée ; clé ou fichier absent (succès, vide) ; lecture en échec (code non nul, rien sur
# la sortie standard, une ligne d'erreur qui nomme le fichier). Les échecs sont provoqués par un
# dossier à la place du fichier et par un `awk` en panne : tous deux tiennent sous root, où un
# fichier en mode 000 reste lisible.
read_outcome() { # read_outcome <commande…> : « rc=<code> out=<sortie> err=<oui|non> »
  local out rc=0
  out="$("$@" 2> "$tmp/err")" || rc=$?
  printf 'rc=%s out=%s err=%s' "$rc" "$(paste -sd'|' - <<< "$out")" "$([[ -s "$tmp/err" ]] && echo oui || echo non)"
}
mkdir -p "$tmp/cfg/.ai/project" "$tmp/vide" "$tmp/panne"
printf 'delivery:\n  barrier: refuse\nreview:\n  risky_paths:\n    - "a/**"\n    - b.sh\n' > "$tmp/cfg/.ai/project/config.yml"
printf 'delivery:\n  barrier: signale\n' > "$tmp/cfg/.ai/config.yml"
printf '#!/bin/bash\necho "awk: panne simulée" >&2\nexit 2\n' > "$tmp/panne/awk"; chmod +x "$tmp/panne/awk"
check "lecteur : valeur trouvée" "rc=0 out=refuse err=non" "$(read_outcome project_config_scalar delivery barrier "" "$tmp/cfg")"
check "lecteur : clé absente" "rc=0 out= err=non" "$(read_outcome project_config_scalar delivery absente "" "$tmp/cfg")"
check "lecteur : fichiers absents" "rc=0 out= err=non" "$(read_outcome project_config_scalar delivery barrier "" "$tmp/vide")"
check "lecteur : liste trouvée" "rc=0 out=a/**|b.sh err=non" "$(read_outcome project_config_list review risky_paths "$tmp/cfg")"
check "lecteur : liste absente" "rc=0 out= err=non" "$(read_outcome project_config_list review absente "$tmp/cfg")"
check "lecteur : clé déclarée" "rc=0 out= err=non" "$(read_outcome project_config_has delivery barrier "" "$tmp/cfg")"
check "lecteur : clé non déclarée" "rc=1 out= err=non" "$(read_outcome project_config_has delivery absente "" "$tmp/cfg")"
for fn in "project_config_scalar delivery barrier ''" "project_config_list review risky_paths" "project_config_has delivery barrier ''"; do
  eval "set -- $fn"; name="$1"; shift
  got="$(PATH="$tmp/panne:$PATH" read_outcome "$name" "$@" "$tmp/cfg")"
  check "lecteur en panne ($name) : échec, rien rendu, erreur dite" "rc=2 out= err=oui" "$got"
done
grep -F -- "$tmp/cfg/.ai/project/config.yml" "$tmp/err" >/dev/null && named=oui || named=non
check "lecteur en panne : le message nomme le fichier" "oui" "$named"
mv "$tmp/cfg/.ai/project/config.yml" "$tmp/cfg.yml"; mkdir "$tmp/cfg/.ai/project/config.yml"
check "fichier présent mais illisible : pas de repli sur .ai/config.yml" "rc=2 out= err=oui" \
  "$(read_outcome project_config_scalar delivery barrier "" "$tmp/cfg")"
check "fichier illisible : liste en échec" "rc=2 out= err=oui" "$(read_outcome project_config_list review risky_paths "$tmp/cfg")"
check "fichier illisible : la variable d'environnement garde sa priorité" "rc=0 out=eteinte err=non" \
  "$(AIC_TEST_BARRIER=eteinte read_outcome project_config_scalar delivery barrier AIC_TEST_BARRIER "$tmp/cfg")"
rmdir "$tmp/cfg/.ai/project/config.yml"; mv "$tmp/cfg.yml" "$tmp/cfg/.ai/project/config.yml"
chmod 000 "$tmp/cfg/.ai/project/config.yml"
# Superutilisateur ou Windows : le fichier reste lisible, le cas n'existe pas.
if [[ ! -r "$tmp/cfg/.ai/project/config.yml" ]]; then
  check "fichier en mode 000 : lecture en échec" "rc=2 out= err=oui" "$(read_outcome project_config_scalar delivery barrier "" "$tmp/cfg")"
fi
chmod 644 "$tmp/cfg/.ai/project/config.yml"

echo
if [ "$fails" -eq 0 ]; then
  echo "✅ test-read-yaml-scalar : PASS"
else
  echo "❌ test-read-yaml-scalar : $fails assertion(s) en échec"
  exit 1
fi
