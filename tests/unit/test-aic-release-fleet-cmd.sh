#!/bin/bash
# Contrat aic-release.sh --print-fleet-cmd : la commande d'état du parc ne vise la
# version du CHANGELOG que si son tag n'existe pas encore (sinon marqueur vX.Y.Z,
# un mot simple que le shell ne lit pas comme une redirection), et propage
# AIC_FLEET_ROOT / AIC_FLEET_BRANCHES. Dépôts factices dans un dossier temporaire
# nettoyé par trap ; le script complet n'est pas lancé.

set -euo pipefail

cd "$(dirname "$0")/../.."
SCRIPT="$PWD/.ai/scripts/aic-release.sh"

TMP="$(mktemp -d)" || { echo "✗ mktemp a échoué" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

g() { git -c user.name=t -c user.email=t@t "$@"; }
fail() { echo "✗ $1 — ligne $2" >&2; exit 1; }

# fleet_cmd <dépôt> [variables d'environnement...] : commande affichée depuis ce dépôt.
fleet_cmd() {
  local d="$1"
  shift
  (cd "$d" && env -u AIC_FLEET_ROOT -u AIC_FLEET_BRANCHES ${1+"$@"} bash "$SCRIPT" --print-fleet-cmd)
}

# Dépôt A : tag v1.15.0 déjà créé, CHANGELOG dont la première section est 1.15.0.
A="$TMP/a"
git init -q -b main "$A"
printf '# CHANGELOG\n\n## [Unreleased]\n\n## [1.15.0] — 2026-10-18\n\n## [1.14.0] — 2026-10-01\n' >"$A/CHANGELOG.md"
g -C "$A" add CHANGELOG.md
g -C "$A" commit -q -m "release"
g -C "$A" tag v1.15.0

out_a="$(fleet_cmd "$A")"
[[ "$out_a" == "bash .ai/scripts/aic-fleet-status.sh --target vX.Y.Z" ]] || fail "tag existant : marqueur attendu, obtenu [$out_a]" "$LINENO"
# Collée telle quelle, la commande ne doit contenir aucun caractère que le shell
# interpréterait (redirection, tube, séparateur) : seul le tag est à remplacer.
case "$out_a" in *['<>|;&']*) fail "marqueur : caractère interprété par le shell dans [$out_a]" "$LINENO" ;; esac
# Commande réellement exécutée depuis la racine du dépôt : c'est l'état du parc
# qui refuse (code 2), avec un message à lui, jamais une redirection du shell.
mkdir "$TMP/parc-vide"
rc=0
err="$(env -u AIC_FLEET_ROOT -u AIC_FLEET_BRANCHES bash -c "$out_a" 2>&1 >/dev/null)" || rc=$?
[[ "$rc" -eq 2 && "$err" == "Aucun dossier de projets"* ]] \
  || fail "marqueur exécuté sans dossier : code 2 et « Aucun dossier de projets » attendus, obtenu $rc [$err]" "$LINENO"
out_root="$(fleet_cmd "$A" "AIC_FLEET_ROOT=$TMP/parc-vide")"
rc=0
err="$(env -u AIC_FLEET_ROOT -u AIC_FLEET_BRANCHES bash -c "$out_root" 2>&1 >/dev/null)" || rc=$?
[[ "$rc" -eq 2 && "$err" == "Version visée introuvable : tag « vX.Y.Z »"* ]] \
  || fail "marqueur exécuté avec dossier : code 2 et « tag vX.Y.Z » introuvable attendus, obtenu $rc [$err]" "$LINENO"
[[ "$out_a" != *v1.15.0* ]] || fail "tag existant : la commande ne doit jamais viser v1.15.0" "$LINENO"

# Dépôt B : section 1.16.0 non taguée en tête.
B="$TMP/b"
git init -q -b main "$B"
printf '# CHANGELOG\n\n## [Unreleased]\n\n## [1.16.0] — 2026-11-01\n\n## [1.15.0] — 2026-10-18\n' >"$B/CHANGELOG.md"
g -C "$B" add CHANGELOG.md
g -C "$B" commit -q -m "prépa"
g -C "$B" tag v1.15.0

out_b="$(fleet_cmd "$B")"
[[ "$out_b" == "bash .ai/scripts/aic-fleet-status.sh --target v1.16.0" ]] || fail "version non taguée : v1.16.0 attendu, obtenu [$out_b]" "$LINENO"

# Propagation des variables : chaque valeur est échappée par printf '%q', et la
# commande réévaluée par un shell restitue exactement les valeurs d'origine.
out_env="$(fleet_cmd "$B" "AIC_FLEET_ROOT=$TMP/un dossier" "AIC_FLEET_BRANCHES=ticketing.apps=source,x=y")"
[[ "$out_env" == *" bash .ai/scripts/aic-fleet-status.sh --target v1.16.0" ]] || fail "variables non propagées : [$out_env]" "$LINENO"
restitue="$(bash -c "${out_env% bash *} env" | grep -E '^AIC_FLEET_(ROOT|BRANCHES)=' | sort)"
attendu="$(printf '%s\n' "AIC_FLEET_BRANCHES=ticketing.apps=source,x=y" "AIC_FLEET_ROOT=$TMP/un dossier")"
[[ "$restitue" == "$attendu" ]] || fail "valeurs restituées différentes : [$restitue]" "$LINENO"

# Sans CHANGELOG : marqueur.
C="$TMP/c"
git init -q -b main "$C"
out_c="$(fleet_cmd "$C")"
[[ "$out_c" == *"--target vX.Y.Z" ]] || fail "sans CHANGELOG : marqueur attendu, obtenu [$out_c]" "$LINENO"

# L'aide mentionne l'option de la commande post-publication.
bash "$SCRIPT" --help 2>&1 | grep -- "--print-fleet-cmd" >/dev/null \
  || { echo "✗ test-aic-release-fleet-cmd : --help ne mentionne pas --print-fleet-cmd ligne $LINENO" >&2; exit 1; }
echo "✅ test-aic-release-fleet-cmd PASS"
