#!/bin/bash
# Non-regression: abstraction VCS Git/TFVC.

set -uo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)" || exit 1
repo_root="$(cd "$script_dir/../.." && pwd)" || exit 1

# shellcheck source=../../.ai/scripts/_vcs.sh
. "$repo_root/.ai/scripts/_vcs.sh"

tmp_dir=$(mktemp -d 2>/dev/null || mktemp -d -t 'vcs-provider-test') || {
  echo "FAIL: impossible de créer le workspace temporaire" >&2
  exit 1
}
[[ -n "$tmp_dir" && -d "$tmp_dir" ]] || exit 1
cleanup() { [[ -n "$tmp_dir" ]] && rm -rf "$tmp_dir"; }
trap cleanup EXIT

workspace="$tmp_dir/workspace"
fake_bin="$tmp_dir/bin"
mkdir -p "$workspace/.ai" "$workspace/src" "$workspace/docs" "$fake_bin" || exit 1
printf '# test index\n' > "$workspace/.ai/index.md"
printf 'content\n' > "$workspace/src/app.cs"
printf 'content\n' > "$workspace/docs/feature spec.md"

cat > "$fake_bin/tf" <<'FAKE_TF'
#!/bin/sh
case "$1" in
  status)
    root="$AI_CONTEXT_FAKE_TFVC_ROOT"
    cat <<EOF
$/Project/src/app.cs
  Change: edit
  Local item: $root/src/app.cs

$/Project/docs/feature spec.md
  Change: add
  Local item: $root/docs/feature spec.md
EOF
    ;;
  *) exit 1 ;;
esac
FAKE_TF
chmod +x "$fake_bin/tf"

failures=0
fail() { echo "FAIL: $*" >&2; failures=$((failures + 1)); }
pass() { echo "PASS: $*"; }

PATH="$fake_bin:$PATH"
export PATH
export AI_CONTEXT_REPO_ROOT="$workspace"
export AI_CONTEXT_FAKE_TFVC_ROOT="$workspace"

cd "$workspace" || exit 1

unset AI_CONTEXT_VCS_PROVIDER
cat > .ai/config.yml <<'YAML'
vcs:
  provider: tfvc
YAML

if [[ "$(vcs_provider)" == "tfvc" ]]; then
  pass "config.yml selectionne tfvc"
else
  fail "provider attendu=tfvc, obtenu=$(vcs_provider)"
fi

mkdir -p .ai/project
cat > .ai/project/config.yml <<'YAML'
coverage:
  roots:
    - src
YAML
if [[ "$(_vcs_config_provider)" == "tfvc" ]]; then
  pass "overlay sans vcs laisse la priorite a .ai/config.yml"
else
  fail "overlay coverage-only masque le provider global: $(_vcs_config_provider 2>/dev/null || true)"
fi

cat > .ai/project/config.yml <<'YAML'
vcs:
  provider: none
YAML
if [[ "$(_vcs_config_provider)" == "none" ]]; then
  pass "provider projet explicitement defini prioritaire sur la config globale"
else
  fail "provider projet attendu=none, obtenu=$(_vcs_config_provider 2>/dev/null || true)"
fi

# Restaurer l'overlay sans provider pour la suite des assertions TFVC.
cat > .ai/project/config.yml <<'YAML'
coverage:
  roots:
    - src
YAML

if [[ "$(vcs_root)" == "$workspace" ]]; then
  pass "racine TFVC resolue"
else
  fail "racine TFVC incorrecte: $(vcs_root)"
fi

if vcs_has_staging_area; then
  fail "tfvc ne doit pas declarer de staging area"
else
  pass "tfvc sans staging area"
fi

pending="$(vcs_pending_paths)"
if grep -Fxq "src/app.cs" <<<"$pending"; then
  pass "pending TFVC: fichier code"
else
  fail "src/app.cs absent des pending: $pending"
fi

if grep -Fxq "docs/feature spec.md" <<<"$pending"; then
  pass "pending TFVC: chemin avec espace"
else
  fail "docs/feature spec.md absent des pending: $pending"
fi

staged="$(vcs_staged_paths)"
if [[ "$staged" == "$pending" && "$(vcs_staged_label)" == "pending" ]]; then
  pass "staged alias pending en TFVC"
else
  fail "alias staged TFVC incorrect: label=$(vcs_staged_label), staged=$staged"
fi

# Sans override ni valeur configurée, la présence du faux client déclenche
# l'auto-détection TFVC dans un workspace frais hors Git.
auto_workspace="$tmp_dir/auto-workspace"
mkdir -p "$auto_workspace/.ai"
printf '# auto index\n' > "$auto_workspace/.ai/index.md"
auto_provider="$(
  cd "$auto_workspace" || exit 1
  AI_CONTEXT_REPO_ROOT="$auto_workspace" bash -c \
    "unset AI_CONTEXT_VCS_PROVIDER; . '$repo_root/.ai/scripts/_vcs.sh'; vcs_provider"
)"
if [[ "$auto_provider" == "tfvc" ]]; then
  pass "auto-detection TFVC apres les configs"
else
  fail "auto-detection attendue=tfvc, obtenue=$auto_provider"
fi

cat > .ai/project/config.yml <<'YAML'
vcs:
  provider: git
YAML
export AI_CONTEXT_VCS_PROVIDER=none
if [[ "$(vcs_provider)" == "none" && -z "$(vcs_pending_paths)" ]]; then
  pass "override environnement none prioritaire et silencieux"
else
  fail "provider none devrait etre silencieux"
fi

# ─── Locale : le parseur ne doit PAS dépendre de libellés anglais ───
# Le client TEE est traduit selon la locale (celui du mainteneur est en FR).
# Matcher `Local item:` renverrait zéro chemin sur un client FR -> aucun touches:
# ne matcherait -> gate de fraîcheur PASSANT au lieu de bloquant (fail-open).
# La détection est donc structurelle : chemin absolu se relativisant sous la racine.
loc_ws="$tmp_dir/locale-ws"
mkdir -p "$loc_ws/src"
loc_tf="$tmp_dir/locale-bin"
mkdir -p "$loc_tf"

make_fake_tf() {
  cat > "$loc_tf/tf" <<EOF
#!/bin/sh
[ "\$1" = status ] || exit 1
cat <<'TFOUT'
$1
TFOUT
EOF
  chmod +x "$loc_tf/tf"
}

run_pending() {
  ( cd "$loc_ws" && PATH="$loc_tf:$PATH" AI_CONTEXT_REPO_ROOT="$loc_ws" \
      AI_CONTEXT_VCS_PROVIDER=tfvc bash -c ". '$repo_root/.ai/scripts/_vcs.sh'; vcs_pending_paths" )
}

make_fake_tf "\$/Projet/src/app.cs
  Change: edit
  Local item: $loc_ws/src/app.cs"
if [[ "$(run_pending)" == "src/app.cs" ]]; then
  pass "pending changes détectés avec libellés EN"
else
  fail "libellés EN : attendu src/app.cs, obtenu '$(run_pending)'"
fi

make_fake_tf "\$/Projet/src/app.cs
  Modification : modifier
  Élément local : $loc_ws/src/app.cs
  Verrou : aucun"
if [[ "$(run_pending)" == "src/app.cs" ]]; then
  pass "pending changes détectés avec libellés FR (locale-agnostique)"
else
  fail "libellés FR : attendu src/app.cs, obtenu '$(run_pending)' — fail-open sur client traduit"
fi

make_fake_tf "\$/Projet/autre/x.cs
  Local item: /ailleurs/hors-workspace/x.cs
  Utilisateur : Huy
  Verrou : aucun
  Date : 2026-07-28"
if [[ -z "$(run_pending)" ]]; then
  pass "aucun faux positif (hors workspace, valeurs non-chemin, chemin serveur)"
else
  fail "faux positif : '$(run_pending)' ne devrait rien produire"
fi

# Git Bash et MSYS2 réécrivent `/recursive` en chemin Windows : le client répond alors « aucun
# changement » avec le code 0. Le faux client imite cette réécriture, sauf si elle est coupée.
for refuse_tiret in non oui; do
  cat > "$loc_tf/tf" <<EOF
#!/bin/sh
[ "\$1" = status ] || exit 1
case "\$2" in
  /*) [ "\$MSYS_NO_PATHCONV" = 1 ] && [ "\$MSYS2_ARG_CONV_EXCL" = '*' ] || exit 0 ;;
  -*) [ "$refuse_tiret" = non ] || exit 1 ;;
esac
printf '  Local item: %s\n' "$loc_ws/src/app.cs"
EOF
  if [[ "$(run_pending)" == "src/app.cs" ]]; then
    pass "Git Bash : changement vu malgré la réécriture de /recursive (tiret refusé : $refuse_tiret)"
  else
    fail "Git Bash : changement perdu (tiret refusé : $refuse_tiret), le contrôle passerait à tort"
  fi
done

# Relevé détaillé en échec, relevé bref accepté : le format bref ne donne aucun chemin lisible. Y
# retomber rendait une liste vide avec le code 0, donc des contrôles acceptés à tort.
cat > "$loc_tf/tf" <<EOF
#!/bin/sh
case "\$*" in *detailed*) exit 1 ;; esac
printf 'app.cs edit $loc_ws/src/app.cs\n'
EOF
if brief_out="$(run_pending 2>/dev/null)"; then
  fail "relevé détaillé en échec : accepté (sortie '$brief_out'), le contrôle passerait à tort"
else
  pass "relevé détaillé en échec : refus, même si le format bref répond"
fi

# Aucun programme par ligne : un relevé de 300 changements n'appelle ni tr ni sed.
{
  printf '#!/bin/sh\n[ "$1" = status ] || exit 1\ncat "%s"\n' "$loc_tf/releve"
} > "$loc_tf/tf"
for ((n = 1; n <= 300; n++)); do printf '  Local item: [POSTE] %s/src//f%s.cs\n' "$loc_ws" "$n"; done > "$loc_tf/releve"
for c in tr sed; do
  printf '#!/bin/sh\necho %s >> "%s"\nexec "%s" "$@"\n' "$c" "$loc_tf/lances" "$(command -v "$c")" > "$loc_tf/$c"
  chmod +x "$loc_tf/$c"
done
: > "$loc_tf/lances"
n="$(run_pending | grep -c '^src/f[0-9]*\.cs$')"
launched="$(wc -l < "$loc_tf/lances" | tr -d ' ')"
rm -f "$loc_tf/tr" "$loc_tf/sed"
if [[ "$n" -eq 300 && "$launched" -le 10 ]]; then
  pass "relevé de 300 changements lu sans programme par ligne ($launched tr ou sed)"
else
  fail "relevé de 300 changements : $n chemins, $launched tr ou sed lancés"
fi

# Windows/TFVC compare la racine sans sensibilité à la casse, tout en gardant
# le suffixe tel que le client l'a rendu et en respectant la frontière dossier.
make_fake_tf "  Local item: c:\\work\\repo\\src\\App.cs
  Local item: c:\\work\\Repo2\\src\\Ignored.cs"
windows_pending="$(
  cd "$loc_ws" || exit 1
  PATH="$loc_tf:/usr/bin:/bin" AI_CONTEXT_REPO_ROOT='C:\Work\Repo' \
    AI_CONTEXT_VCS_PROVIDER=tfvc bash -c ". '$repo_root/.ai/scripts/_vcs.sh'; vcs_pending_paths"
)"
if [[ "$windows_pending" == "src/App.cs" ]]; then
  pass "tf status Windows relativisé sans sensibilité à la casse"
else
  fail "tf status Windows : attendu src/App.cs seul, obtenu '$windows_pending'"
fi

# La comparaison Windows doit aussi suivre la casse Unicode quand Bash dispose
# d'une locale UTF-8. Le choix reprend le motif déjà utilisé par le test du
# compteur de contexte ; aucune locale particulière n'est supposée installée.
utf8_locale=$(locale -a 2>/dev/null \
  | awk 'tolower($0) ~ /^(c[._]|en_us[._])utf-?8$/ && !found {print; found=1}')
if [[ -n "$utf8_locale" ]]; then
  unicode_result_file="$tmp_dir/unicode-result"
  saved_lc_all_set="${LC_ALL+x}"
  saved_lc_all="${LC_ALL-}"
  LC_ALL="$utf8_locale"
  export LC_ALL

  shopt -u nocasematch
  _vcs_relativize_path \
    'C:/Travail/Équipe' 'c:/travail/équipe/SRC/Äpp.cs' > "$unicode_result_file"
  unicode_result=$(cat "$unicode_result_file")
  if [[ "$unicode_result" == 'SRC/Äpp.cs' ]]; then
    pass "chemin Windows Unicode relativisé avec suffixe original"
  else
    fail "chemin Windows Unicode : attendu SRC/Äpp.cs, obtenu '$unicode_result'"
  fi
  if shopt -q nocasematch; then
    fail "relativize a activé nocasematch dans le shell parent"
  else
    pass "nocasematch désactivé reste désactivé après relativize"
  fi

  _vcs_relativize_path \
    'C:/Travail/Équipe' 'c:/travail/équipe2/src/App.cs' > "$unicode_result_file"
  unicode_result=$(cat "$unicode_result_file")
  if [[ "$unicode_result" == 'c:/travail/équipe2/src/App.cs' ]]; then
    pass "frontière du dossier Windows Unicode préservée"
  else
    fail "frontière Windows Unicode : chemin voisin relativisé à tort en '$unicode_result'"
  fi

  shopt -s nocasematch
  _vcs_relativize_path \
    '/Travail/Équipe' '/travail/équipe/src/App.cs' > "$unicode_result_file"
  unicode_result=$(cat "$unicode_result_file")
  if [[ "$unicode_result" == '/travail/équipe/src/App.cs' ]]; then
    pass "chemin POSIX reste sensible à la casse avec nocasematch parent actif"
  else
    fail "chemin POSIX relativisé à tort avec nocasematch parent actif : '$unicode_result'"
  fi
  if shopt -q nocasematch; then
    pass "nocasematch activé reste activé après relativize"
  else
    fail "relativize a désactivé nocasematch dans le shell parent"
  fi
  shopt -u nocasematch

  make_fake_tf "  Local item: c:\\travail\\équipe\\SRC\\Äpp.cs
  Local item: c:\\travail\\équipe2\\src\\Ignored.cs"
  windows_utf8_pending="$(
    cd "$loc_ws" || exit 1
    LC_ALL="$utf8_locale" PATH="$loc_tf:/usr/bin:/bin" \
      AI_CONTEXT_REPO_ROOT='C:\Travail\Équipe' \
      AI_CONTEXT_VCS_PROVIDER=tfvc \
      bash -c ". '$repo_root/.ai/scripts/_vcs.sh'; vcs_pending_paths"
  )"
  if [[ "$windows_utf8_pending" == 'SRC/Äpp.cs' ]]; then
    pass "tf status Windows Unicode relativisé sans perdre le suffixe"
  else
    fail "tf status Windows Unicode : attendu SRC/Äpp.cs seul, obtenu '$windows_utf8_pending'"
  fi

  if [[ -n "$saved_lc_all_set" ]]; then
    LC_ALL="$saved_lc_all"
    export LC_ALL
  else
    unset LC_ALL
  fi
else
  pass "comparaison Windows Unicode ignorée : aucune locale UTF-8 disponible"
fi

# ─── Régression : normalisation des chemins (fail-open TFVC, trouvé par l'E2E) ───
# `_vcs_normalize_path` collapsait les slashes répétés via une substitution bash
# qui INSÉRAIT un backslash littéral (`/a/b//c` -> `/a/b\/c`). Conséquence : la
# relativisation échouait, `vcs_pending_paths` renvoyait un chemin ABSOLU, aucun
# `touches:` ne matchait, et `check-feature-freshness --staged --strict` PASSAIT
# au lieu de bloquer — un fail-open silencieux du gate cœur en TFVC.
norm_cases="
/a/b/proj|/a/b//proj/src/x.cs|src/x.cs
/a/b//proj|/a/b/proj/src/x.cs|src/x.cs
/a/b/proj|/a/b///proj/src/x.cs|src/x.cs
/a/b/proj|\\a\\b\\proj\\src\\x.cs|src/x.cs
/a/b/proj|/a/b/proj/src/x.cs|src/x.cs
C:\Work\Repo|c:\work\repo\src\App.cs|src/App.cs
C:\Work\Repo|c:\work\Repo2\src\App.cs|c:/work/Repo2/src/App.cs
/Work/Repo|/work/repo/src/App.cs|/work/repo/src/App.cs
C:\Work\Repo\|c:\work\repo\src\App.cs|src/App.cs
/a/b/proj/|/a/b/proj/src/x.cs|src/x.cs
C:\|c:\src\App.cs|src/App.cs
\\\\Server\Share\Repo|\\\\server\share\repo\src\App.cs|src/App.cs
\\\\Server\Share\Repo|\\\\server\share\Repo2\src\App.cs|//server/share/Repo2/src/App.cs
/c/Work/Repo|C:\Work\Repo\src\App.cs|src/App.cs
/c/Work/Repo/|c:\work\repo\src\App.cs|src/App.cs
/cygdrive/c/Work/Repo|C:\Work\Repo\src\App.cs|src/App.cs
/c/Work/Repo|D:\Work\Repo\src\App.cs|D:/Work/Repo/src/App.cs
/c|C:\src\App.cs|src/App.cs
/cache/Repo|C:\cache\Repo\a.cs|C:/cache/Repo/a.cs
"
# NB : process substitution et non pipe — un `... | while` tourne dans un
# sous-shell et perdrait les incréments de $failures (le test afficherait FAIL
# mais sortirait 0, donc ne gaterait rien).
while IFS='|' read -r nroot npath nexp; do
  [[ -n "$nroot" ]] || continue
  ngot="$(_vcs_relativize_path "$nroot" "$npath")"
  if [[ "$ngot" == "$nexp" ]]; then
    pass "relativize($nroot, $npath) = $nexp"
  else
    fail "relativize($nroot, $npath) = '$ngot' au lieu de '$nexp' (fail-open possible)"
  fi
  case "$ngot" in
    *'\\'*) fail "relativize a produit un backslash littéral : $ngot" ;;
  esac
  case "$nexp" in
    /*|[A-Za-z]:/*) ;;
    *)
      case "$ngot" in
        /*|[A-Za-z]:/*) fail "relativize a renvoyé un chemin absolu ($ngot) : aucun touches: ne matcherait" ;;
      esac
      ;;
  esac
done < <(printf '%s\n' "$norm_cases")

# ─── Recherche de la racine : elle se termine toujours ───
# Un hook lancé par git sous Windows a un PWD de la forme `C:/depot` ; la remontée, qui n'atteignait
# jamais `/`, tournait sans fin et bloquait le commit. Lancée depuis un dossier vide : hors Windows,
# la remontée d'un chemin relatif passait par `.`.
mkdir -p "$tmp_dir/vide"
# Le chemin réseau n'est joué que hors Windows, où la recherche du serveur prend plusieurs secondes.
starts=('C:/depot/absent' 'C:' 'relatif/absent' '/absent/du/disque')
case "${OSTYPE:-}" in msys*|cygwin*) ;; *) starts+=('//serveur/partage/depot') ;; esac
for start in "${starts[@]}"; do
  ( cd "$tmp_dir/vide" && _vcs_find_ai_root "$start" ) >/dev/null 2>&1 & find_pid=$!
  for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 "$find_pid" 2>/dev/null || break; sleep 0.5; done
  if kill -9 "$find_pid" 2>/dev/null; then
    fail "_vcs_find_ai_root ne se termine pas depuis « $start »"
  else
    pass "_vcs_find_ai_root se termine depuis « $start »"
  fi
  wait "$find_pid" 2>/dev/null
done
[[ "$(_vcs_find_ai_root "$workspace/src")" == "$workspace" ]] \
  && pass "_vcs_find_ai_root remonte jusqu'au dossier qui contient .ai/index.md" \
  || fail "_vcs_find_ai_root ne trouve pas $workspace depuis $workspace/src"

if [[ "$failures" -gt 0 ]]; then
  echo "$failures échec(s)" >&2
  exit 1
fi

echo "OK"
