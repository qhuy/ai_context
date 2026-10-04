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

echo
if [ "$fails" -eq 0 ]; then
  echo "✅ test-read-yaml-scalar : PASS"
else
  echo "❌ test-read-yaml-scalar : $fails assertion(s) en échec"
  exit 1
fi
