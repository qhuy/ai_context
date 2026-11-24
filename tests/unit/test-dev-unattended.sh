#!/bin/bash
# test-dev-unattended.sh — activation de l'option de chantier autonome
# (workflow/aic-dev-chantier-autonome, lot 2, décision 13 du cadrage) :
#   - variable AI_CONTEXT_DEV_UNATTENDED absente : option éteinte (défaut) ;
#   - variable posée pour la commande : option allumée ;
#   - variable héritée d'un shell parent qui l'exporte : allumée ; non exportée : éteinte ;
#   - toute autre valeur que 1 exactement : éteinte, valeur affichée comme ignorée ;
#   - clé de même sens dans un fichier de configuration du dépôt (.ai/project/config.yml,
#     .ai/config.yml, fichier forcé par AI_CONTEXT_CONFIG_FILE) : n'allume jamais l'option ;
#   - `aic.sh dev` affiche l'état ; hors de cette ligne, la sortie est identique
#     option éteinte et option allumée ; la constante ON suit les arrêts levés (lot 4).

set -euo pipefail
# Isolation : une variable posée sur le poste fausserait les cas « absente ».
unset AI_CONTEXT_DEV_UNATTENDED AI_CONTEXT_CONFIG_FILE AI_CONTEXT_FULL_TEST_CMD
unset AI_CONTEXT_DEBATE_COCKPIT AI_CONTEXT_DEBATE_CODEX_ARGS AI_CONTEXT_DEBATE_CLAUDE_ARGS

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-unattended.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

failures="$tmp/failures"
: > "$failures"
fail_mark() { echo x >> "$failures"; }
check() {
  local label="$1" expected="$2" actual="$3"
  if [[ "$actual" == "$expected" ]]; then
    echo "  ✓ $label"
  else
    echo "  ✗ $label"
    echo "      attendu : $expected"
    echo "      obtenu  : $actual"
    fail_mark
  fi
}

dv="$tmp/dev"
mkdir -p "$dv/.ai/scripts" "$dv/.ai/project"
for script in _lib.sh _vcs.sh aic.sh check-baseline-regression.sh; do
  cp "$source_root/.ai/scripts/$script" "$dv/.ai/scripts/$script"
done
printf 'docs_root: ".docs"\n' > "$dv/.ai/config.yml"
git -C "$dv" init -q 2>/dev/null

run_dev() { ( cd "$dv" && bash .ai/scripts/aic.sh dev ); }
state_line() { printf '%s\n' "$1" | grep '^- AI_CONTEXT_DEV_UNATTENDED : ' || true; }

OFF_ABSENT="- AI_CONTEXT_DEV_UNATTENDED : éteinte (variable absente, défaut)"
ON="- AI_CONTEXT_DEV_UNATTENDED : allumée (variable AI_CONTEXT_DEV_UNATTENDED=1) ; arrêts levés : la planification d'un chantier (aic.sh dev plan) crée sa branche de suivi et sa PR en brouillon sans accord ; la ronde unique de correction devient une boucle sans plafond (aic.sh dev round), et un lot qui ne progresse plus part en PR en brouillon « non abouti » ; les cas D, le go et les passages de relais suivent le classement des situations d'arrêt (dev-chantier.md : choix inscrit, lot complémentaire, relance, ou blocage) ; en fin de chantier, aic.sh dev finish dépose le compte rendu sur la branche de suivi et sort sa PR du brouillon"

echo "[1/5] variable absente, posée pour la commande, héritée"
rc=0; out_off="$(run_dev)" || rc=$?
check "absente : code 0" "0" "$rc"
check "absente : option éteinte" "$OFF_ABSENT" "$(state_line "$out_off")"

rc=0; out_on="$(AI_CONTEXT_DEV_UNATTENDED=1 run_dev)" || rc=$?
check "posée pour la commande : code 0" "0" "$rc"
check "posée pour la commande : option allumée" "$ON" "$(state_line "$out_on")"

# Terminal parent : un shell exporte la variable, un shell enfant lance aic.sh dev.
out="$(cd "$dv" && export AI_CONTEXT_DEV_UNATTENDED=1 && bash -c 'bash .ai/scripts/aic.sh dev')"
check "héritée d'un parent qui l'exporte : allumée" "$ON" "$(state_line "$out")"
# shellcheck disable=SC2030,SC2031
out="$(cd "$dv" && AI_CONTEXT_DEV_UNATTENDED=1; : "$AI_CONTEXT_DEV_UNATTENDED"; bash -c 'bash .ai/scripts/aic.sh dev')"
check "posée sans export dans le parent : éteinte" "$OFF_ABSENT" "$(state_line "$out")"

echo "[2/5] valeurs autres que 1"
for value in "" "0" "true" "yes" "on" "01" " 1" "1 " "1.0"; do
  out="$(AI_CONTEXT_DEV_UNATTENDED="$value" run_dev)"
  check "valeur « $value » : éteinte et signalée" \
    "- AI_CONTEXT_DEV_UNATTENDED : éteinte (valeur « $value » ignorée : seule la valeur 1 allume l'option)" \
    "$(state_line "$out")"
done

echo "[3/5] clé de même sens dans un fichier de configuration du dépôt"
keys='dev:\n  unattended: 1\nAI_CONTEXT_DEV_UNATTENDED: 1\nai_context_dev_unattended: true\n'
printf "$keys" > "$dv/.ai/project/config.yml"
check "clé dans .ai/project/config.yml : éteinte" "$OFF_ABSENT" "$(state_line "$(run_dev)")"
rm -f "$dv/.ai/project/config.yml"
printf "docs_root: \".docs\"\n$keys" > "$dv/.ai/config.yml"
check "clé dans .ai/config.yml : éteinte" "$OFF_ABSENT" "$(state_line "$(run_dev)")"
printf 'docs_root: ".docs"\n' > "$dv/.ai/config.yml"
printf "$keys" > "$tmp/forced-config.yml"
check "clé dans un fichier forcé par AI_CONTEXT_CONFIG_FILE : éteinte" "$OFF_ABSENT" \
  "$(state_line "$(AI_CONTEXT_CONFIG_FILE="$tmp/forced-config.yml" run_dev)")"
check "clé en fichier et variable à 0 : éteinte" \
  "- AI_CONTEXT_DEV_UNATTENDED : éteinte (valeur « 0 » ignorée : seule la valeur 1 allume l'option)" \
  "$(state_line "$(AI_CONTEXT_CONFIG_FILE="$tmp/forced-config.yml" AI_CONTEXT_DEV_UNATTENDED=0 run_dev)")"

echo "[4/5] option éteinte = sortie inchangée hors de la ligne d'état"
strip() { printf '%s\n' "$1" | grep -v '^- AI_CONTEXT_DEV_UNATTENDED : '; }
check "sortie identique hors ligne d'état (absente / allumée)" "$(strip "$out_off")" "$(strip "$out_on")"
check "une seule ligne d'état" "1" "$(printf '%s\n' "$out_on" | grep -c 'AI_CONTEXT_DEV_UNATTENDED : ')"

echo "[5/5] lecture directe de l'environnement, jamais par la configuration"
# Depuis le lot 5, la fonction vit dans _lib.sh : tous les scripts sont examinés.
check "aucune lecture de la variable par read_config ou project_config_*" "0" \
  "$(cat "$source_root"/.ai/scripts/*.sh | grep -c 'project_config_[a-z]* .*UNATTENDED\|read_config .*UNATTENDED' || true)"
check "la variable n'est lue que dans _dev_unattended_label (_lib.sh)" "0" \
  "$(for s in "$source_root"/.ai/scripts/*.sh; do awk '/^_dev_unattended_label\(\)/{f=1} f&&/^}/{f=0;next} !f && /\$\{?AI_CONTEXT_DEV_UNATTENDED/' "$s"; done | wc -l | tr -d '[:space:]')"
check "_dev_unattended_label définie une seule fois, dans _lib.sh" ".ai/scripts/_lib.sh" \
  "$(cd "$source_root" && grep -l '^_dev_unattended_label()' .ai/scripts/*.sh | paste -sd' ' -)"

echo
fails="$(wc -l < "$failures" | tr -d '[:space:]')"
if [[ "$fails" -ne 0 ]]; then
  echo "❌ test-dev-unattended : $fails échec(s)"
  exit 1
fi
echo "✅ test-dev-unattended PASS"
