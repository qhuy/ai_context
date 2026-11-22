#!/bin/bash
# test-check-text-hygiene.sh — check-text-hygiene.sh signale les caractères
# invisibles ou trompeurs et les chemins personnels des fichiers suivis, tolère
# les emoji et les repères neutres, lit les .jinja, et rend le dépôt réel propre.
#
# Aucun caractère visé ni chemin personnel n'est écrit en clair dans ce fichier :
# les octets sont produits par printf (échappes octales), les chemins par une
# variable, pour que le contrôle ne se signale pas lui-même.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
script="$repo_root/.ai/scripts/check-text-hygiene.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-text-hygiene.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fails=0
ok() { printf '  ✓ %s\n' "$1"; }
ko() { printf '  ✗ %s\n' "$1" >&2; fails=$((fails + 1)); }

new_repo() {
  mkdir -p "$1"
  git -C "$1" init -q
}

run_check() {
  rc=0
  out="$(bash "$script" --root="$1" 2>&1)" || rc=$?
}

expect_hit() {
  if printf '%s\n' "$out" | grep -qF -- "$2"; then ok "$1"; else ko "$1 (attendu : $2)"; fi
}
expect_miss() {
  if printf '%s\n' "$out" | grep -qF -- "$2"; then ko "$1 (signalé à tort : $2)"; else ok "$1"; fi
}

echo "[1/6] cas positifs : chaque défaut est signalé à son fichier et sa ligne"
dirty="$tmp/dirty"
new_repo "$dirty"
mkdir -p "$dirty/template/docs"
printf 'titre\nmot\342\200\213collé\n' > "$dirty/zero-width.md"
printf '#!/bin/bash\necho "abc\342\200\256def"\n' > "$dirty/bidi.sh"
printf 'prix\302\240: 12\n' > "$dirty/nbsp.txt"
printf 'ligne 1\n46\342\200\257684 jetons\n' > "$dirty/template/docs/fine.md.jinja"
printf '\357\273\277# titre\n' > "$dirty/bom.md"
printf 'a\342\201\246b\342\201\251c\n' > "$dirty/isolate.md"
mac_name=alice
printf 'voir %s\n' "/Users/$mac_name/projet/README.md" > "$dirty/mac-path.md"
linux_name=bob
printf 'ligne\nracine : %s\n' "/home/$linux_name/depot/" > "$dirty/template/docs/linux.md.jinja"
git -C "$dirty" add -A
run_check "$dirty"
[[ "$rc" -eq 1 ]] && ok "sortie 1 sur un dépôt fautif" || ko "sortie 1 attendue, obtenu $rc"
expect_hit "espace de largeur nulle" "zero-width.md:2: U+200B caractère de largeur nulle"
expect_hit "forçage de direction" "bidi.sh:2: U+202E marque de direction bidirectionnelle"
expect_hit "espace insécable" "nbsp.txt:1: U+00A0 espace insécable ou inhabituelle"
expect_hit "fichier .jinja lu" "template/docs/fine.md.jinja:2: U+202F espace insécable ou inhabituelle"
expect_hit "marque d'ordre des octets" "bom.md:1: U+FEFF caractère de largeur nulle"
expect_hit "isolat de direction ouvrant" "isolate.md:1: U+2066 marque de direction bidirectionnelle"
expect_hit "isolat de direction fermant" "isolate.md:1: U+2069 marque de direction bidirectionnelle"
expect_hit "chemin personnel macOS" "mac-path.md:1: chemin personnel /Users/$mac_name/"
expect_hit "chemin personnel Linux dans un .jinja" "template/docs/linux.md.jinja:2: chemin personnel /home/$linux_name/"
expect_hit "décompte des défauts" "9 défaut(s)"

echo "[2/6] cas négatifs : emoji, texte français et repères neutres tolérés"
clean="$tmp/clean"
new_repo "$clean"
mkdir -p "$clean/template"
# Pouce, famille composée par liants de largeur nulle, cœur avec sélecteur de variante.
printf 'ok \360\237\221\215 famille \360\237\221\250\342\200\215\360\237\221\251\342\200\215\360\237\221\247 cœur \342\235\244\357\270\217\n' > "$clean/emoji.md"
printf 'Déjà vu : « été » à Noël, ça marche !\n' > "$clean/francais.md"
{
  printf '%s\n' '- macOS : /Users/<nom>/projet'
  printf '%s\n' '- Linux : /home/{user}/projet et /home/$USER/projet'
  printf '%s\n' '- élidé : /Users/.../projet, racine seule : /Users/'
  printf '%s\n' '- adresse web : https://example.com/home/docs/'
} > "$clean/template/reperes.md.jinja"
# Fichier binaire (octet nul) contenant les octets d'une espace insécable : ignoré.
printf 'BIN\000\302\240\000' > "$clean/image.bin"
# Fichier non suivi fautif : hors du périmètre.
git -C "$clean" add -A
printf 'non suivi\342\200\213\n' > "$clean/non-suivi.md"
run_check "$clean"
[[ "$rc" -eq 0 ]] && ok "sortie 0 sur un dépôt propre" || ko "sortie 0 attendue, obtenu $rc : $out"
expect_miss "emoji composés tolérés" "emoji.md"
expect_miss "texte français toléré" "francais.md"
expect_miss "repères neutres tolérés" "reperes.md.jinja"
expect_miss "binaire ignoré" "image.bin"
expect_miss "fichier non suivi ignoré" "non-suivi.md"

echo "[3/6] usage : un dossier hors dépôt git est refusé"
mkdir -p "$tmp/pas-git"
run_check "$tmp/pas-git"
[[ "$rc" -eq 2 ]] && ok "sortie 2 hors dépôt git" || ko "sortie 2 attendue, obtenu $rc"

echo "[4/6] un fichier suivi illisible fait échouer le contrôle"
locked="$tmp/locked"
new_repo "$locked"
printf 'propre\n' > "$locked/a.md"
printf 'propre\n' > "$locked/verrou.md"
git -C "$locked" add -A
chmod 000 "$locked/verrou.md"
if [[ -r "$locked/verrou.md" ]]; then
  ok "cas sauté : fichier encore lisible (exécution en superutilisateur)"
else
  run_check "$locked"
  [[ "$rc" -eq 2 ]] && ok "sortie 2 sur un fichier suivi illisible" || ko "sortie 2 attendue, obtenu $rc"
  expect_hit "fichier illisible nommé" "verrou.md: fichier suivi illisible"
  expect_miss "aucun succès annoncé" "aucun caractère invisible"
fi
chmod 644 "$locked/verrou.md"

echo "[5/6] la CI se déclenche pour chaque racine suivie du dépôt"
workflow="$repo_root/.github/workflows/ai-context-check.yml"
uncovered=""
for entry in $(git -C "$repo_root" ls-files | awk -F/ '{ print (NF > 1 ? $1 "/" : $1) }' | sort -u); do
  case "$entry" in
    */) pattern="'${entry}**'" ;;
    *.md) pattern="'*.md'" ;;
    *) pattern="'$entry'" ;;
  esac
  grep -qF -- "      - $pattern" "$workflow" || uncovered="$uncovered $entry"
done
[[ -z "$uncovered" ]] && ok "toutes les racines suivies déclenchent la CI" || ko "racines sans déclencheur :$uncovered"

echo "[6/6] le dépôt ai_context lui-même est propre"
run_check "$repo_root"
[[ "$rc" -eq 0 ]] && ok "dépôt réel sans défaut" || ko "dépôt réel fautif : $out"

echo
if [[ "$fails" -ne 0 ]]; then
  echo "❌ test-check-text-hygiene : $fails échec(s)"
  exit 1
fi
echo "✅ test-check-text-hygiene PASS"
