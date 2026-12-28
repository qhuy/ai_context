#!/bin/bash
# test-starter-engine.sh — core/starter-engine (lot 1 du cahier « socles techniques »).
#
# Prouve la mécanique de génération du code de départ, exigence par exigence :
#   GEN-1  question `starter_code` : booléen, défaut false, posée seulement si une
#          techno est choisie ;
#   GEN-2  chemins générés selon back_tech × front_tech, et aucun sans starter_code ;
#   GEN-3  génération unique : code modifié intact, fichier supprimé non recréé,
#          activation à l'update qui crée le code ; deux passes, aucun `.rej` ;
#   GEN-4  fichiers de code copiés octet pour octet ; seuls les fichiers qui portent
#          le nom du projet sont des gabarits ;
#   GEN-5  Makefile racine : cibles, arrêt au premier échec (témoin), profil de
#          conformité déduit du contrat, valeur fournie prioritaire ;
#   GEN-6  infra/compose.yaml valide, versions figées, données d'essai, aucun secret
#          réel (deux détecteurs, chacun avec son témoin) ;
#   GEN-7  touches des fiches de scope et globs Cursor = chemins de l'arborescence ;
#   GEN-8  .github/workflows/app-ci.yml : six étapes exécutées en local, témoins,
#          absent sans Git ou sans CI ;
#   GEN-9  quality gate qui cite make check ; quality.full_test_cmd lance la même
#          suite par starter.mk, même quand le projet a gardé son Makefile ;
#   matrice CI du gabarit (lancement à vide puis réel de chaque entrée) et
#   compatibilité depuis la dernière étiquette publiée.
#
# AIC_STARTER_LIVE=1 démarre aussi les services de infra/compose.yaml (Docker) pour
# deux projets, mesure leur temps de démarrage et prouve leur isolation, et lance
# le vrai make check des entrées de la matrice dont le back est livré ; sans
# cette variable, le volet est annoncé sauté. AIC_STARTER_LIVE_MATRIX=0 garde les services
# et saute les seuls make check réels, quand la matrice GitHub les joue déjà.
# Back livré (core/starter-go-api pour go) : ses contrôles réels demandent Docker
# et PostgreSQL ; ce test éprouve la mécanique du moteur, donc il remplace le
# Makefile d'un back livré par le bouchon du moteur (stub_back) avant ses propres
# contrôles. Le socle réel est prouvé par tests/unit/test-starter-<techno>-api.sh.
# AIC_STARTER_REQUIRE_TOOLS=1 (CI) : un prérequis absent fait échouer le test au
# lieu de le sauter, Docker compris.
# registre: modules=code-de-depart,rendu-et-regles,cadre-agents plus=tag:v[0-9]* plus=tests/lib/parallele.sh audit=live

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "✗ $1" >&2; exit 1; }
ok() { echo "  ✓ $1"; }
# grep silencieux qui lit toute son entrée : sous pipefail, `cmd | grep -q` peut
# faire échouer cmd par SIGPIPE quand grep s'arrête à la première ligne.
gq() { grep "$@" >/dev/null; }

require="${AIC_STARTER_REQUIRE_TOOLS:-0}"
for bin in copier yq jq git make; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    [[ "$require" == 1 ]] && fail "prérequis absent : $bin (AIC_STARTER_REQUIRE_TOOLS=1)"
    echo "⏭️  test-starter-engine SKIP ($bin absent)"; exit 0
  fi
done
# `make check` lit le profil du contrat avec un yq mikefarah v4 qui accepte
# --yaml-fix-merge-anchor-to-spec=true, sinon par Docker (template/starter.mk).
# Sans l'un ni l'autre, les rendus et leurs contrôles de fichiers tournent ; seuls
# sont sautés les blocs qui lancent `make check`, `make conformance` ou
# `make conformance-profile`, chacun avec une ligne ⏭️ qui le dit.
has_yaml_reader=1
if ! yq --yaml-fix-merge-anchor-to-spec=true -n 1 >/dev/null 2>&1 && ! docker info >/dev/null 2>&1; then
  [[ "$require" == 1 ]] && fail "prérequis absent : lecteur YAML pour le profil de conformité (yq mikefarah v4 ou Docker) (AIC_STARTER_REQUIRE_TOOLS=1)"
  has_yaml_reader=0
fi
# `make check` construit aussi la suite de conformité, avec Go ou par Docker : une machine qui n'a ni
# l'un ni l'autre, comme le Mac de GitHub, ne peut pas le jouer.
if [[ "$has_yaml_reader" -eq 1 ]] && ! go version >/dev/null 2>&1 && ! docker info >/dev/null 2>&1; then
  [[ "$require" == 1 ]] && fail "prérequis absent : Go ou Docker pour la suite de conformité (AIC_STARTER_REQUIRE_TOOLS=1)"
  echo "  ⏭️  ni Go ni Docker : les blocs qui lancent make check sont sautés comme sans lecteur YAML"
  has_yaml_reader=0
fi
has_docker=0
# Un Docker en mode conteneurs Windows ne peut lancer aucune des images Linux du projet.
if command -v docker >/dev/null 2>&1 && [[ "$(docker info --format '{{.OSType}}' 2>/dev/null)" == linux ]] && docker compose version >/dev/null 2>&1; then
  has_docker=1
fi
[[ "$require" != 1 || "$has_docker" -eq 1 ]] || fail "prérequis absent : Docker avec Compose v2 (AIC_STARTER_REQUIRE_TOOLS=1)"

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-starter-engine.XXXXXX")"
live_projects=()
cleanup() {
  local lp
  for lp in ${live_projects[@]+"${live_projects[@]}"}; do
    docker compose -p "$(make -s -C "$lp" compose-project 2>/dev/null)" -f "$lp/infra/compose.yaml" down -v >/dev/null 2>&1 || true
  done
  # Un cache Go en lecture seule ferait échouer le nettoyage, donc un test réussi.
  chmod -R u+w "$tmp" 2>/dev/null || true
  rm -rf "$tmp"
}
trap cleanup EXIT

# Source jetable non versionnée : arbre de travail courant, rendu par `copier copy`.
src="$tmp/src"
mkdir -p "$src"
cp "$repo_root/copier.yml" "$src/copier.yml"
cp -R "$repo_root/template" "$src/template"

. "$repo_root/tests/lib/parallele.sh"
# render <nom> [clé=valeur...] : fullstack par défaut, surchargeable.
render() {
  local name="$1"; shift
  local data=() kv
  for kv in "$@"; do data+=(--data "$kv"); done
  copier copy --defaults --trust --data project_name="starter-$name" \
    ${data[@]+"${data[@]}"} "$src" "$tmp/$name" >"$tmp/$name.log" 2>&1 \
    || { tail -n 30 "$tmp/$name.log"; fail "$name : rendu copier échoué"; }
}
answer() { grep -E "^$2:" "$1/.copier-answers.yml" | sed 's/^[^:]*: *//' || true; }

# Chemins du code de départ attendus. $1 back, $2 front, $3 ci (yes|no),
# $4 dossier de la fiche back, $5 dossier de la fiche front.
expected_starter_files() {
  local back="$1" front="$2" ci="$3" bdir="$4" fdir="$5"
  printf '%s\n' Makefile starter.mk .env.example .gitignore docs/starter.md \
    infra/compose.yaml infra/postgres/init/01-databases.sql infra/idp/realm-app.json \
    apps/api/openapi.yaml .docs/features/core/starter-platform.md
  # Suite de conformité (core/starter-api-contract), rendue avec tout code de départ.
  ( cd "$repo_root/template" && find infra/conformance -type f )
  if [[ "$back" != none ]]; then
    # Fichiers du dossier de la techno (Makefile provisoire, ou socle livré).
    ( cd "$repo_root/template/apps/{% if back_tech == '$back' %}api{% endif %}" && find . -type f ) \
      | sed -e 's#^\./#apps/api/#' -e 's#\.jinja$##'
    printf '%s\n' ".docs/features/$bdir/starter-back.md"
  fi
  case "$front" in
    react)
      ( cd "$repo_root/template/apps/{% if front_tech == 'react' %}web{% endif %}" && find . -type f ) \
        | sed -e 's#^\./#apps/web/#' -e 's#\.jinja$##' ;;
    expo|flutter)
      ( cd "$repo_root/template/apps/{% if front_tech == '$front' %}mobile{% endif %}" && find . -type f ) \
        | sed -e 's#^\./#apps/mobile/#' -e 's#\.jinja$##' ;;
  esac
  # Client généré, sous noms conditionnels : TypeScript (core/starter-expo-app,
  # core/starter-react-web) ou Dart (core/starter-flutter-app).
  local client_cond=
  case "$front" in
    expo|react) client_cond="{% if front_tech in ['expo', 'react'] %}" ;;
    flutter) client_cond="{% if front_tech == 'flutter' %}" ;;
  esac
  if [[ -n "$client_cond" ]]; then
    ( cd "$repo_root/template/packages/api-client" && find . -type f | grep -F -- "$client_cond" ) \
      | sed -E -e 's#^\./#packages/api-client/#' -e 's#\{% if [^%]*%\}([^{]*)\{% endif %\}#\1#g'
  fi
  if [[ "$front" != none ]]; then
    printf '%s\n' packages/api-client/Makefile packages/api-client/openapi.yaml ".docs/features/$fdir/starter-front.md"
  fi
  if [[ "$ci" == yes ]]; then printf '%s\n' .github/workflows/app-ci.yml .github/dependabot.yml; fi
}
# Un make check réel laisse ses sorties dans le projet (obj/, .venv/, caches) : ce que les
# .gitignore livrés ignorent n'est pas du code de départ. Un fichier livré par le gabarit
# mais ignoré manquerait, lui, à la liste attendue.
without_ignored() { # liste de chemins sur l'entrée standard, depuis la racine du projet
  local list ignored
  list="$(cat)"
  ignored="$(git --git-dir="$tmp/ignore.git" --work-tree=. -c core.excludesFile=/dev/null check-ignore --no-index --stdin <<<"$list" || true)"
  grep -vxF -f <(printf '%s\n' "$ignored" | sed '/^$/d') <<<"$list" | sed '/^$/d' || true
}
git init -q --bare "$tmp/ignore.git"
actual_starter_files() {
  ( cd "$1"
    # infra/conformance/bin, apps/*/bin : sorties de make check, ignorées par git.
    { find apps packages infra -type f -not -path 'infra/conformance/bin/*' -not -path 'apps/*/bin/*' \
        -not -path '*/node_modules/*' -not -path 'apps/mobile/dist/*' -not -path 'apps/mobile/coverage/*' -not -path 'apps/mobile/.expo/*' \
        -not -path 'apps/web/out/*' -not -path 'apps/web/.next/*' -not -path 'apps/web/coverage/*' \
        -not -path '*/.dart_tool/*' -not -path 'apps/mobile/build/*' -not -path 'packages/api-client/build/*' \
        -not -path 'apps/mobile/.flutter-plugins*' -not -path 'apps/mobile/lib/l10n/app_localizations*' \
        -not -path 'apps/mobile/android/local.properties' -not -path 'apps/mobile/android/.gradle/*' \
        -not -path 'apps/mobile/android/gradlew*' -not -path 'apps/mobile/android/gradle/wrapper/gradle-wrapper.jar' \
        -not -path 'apps/mobile/android/app/src/main/java/*' -not -path 'apps/mobile/ios/Flutter/Generated.xcconfig' \
        -not -path 'apps/mobile/ios/Flutter/flutter_export_environment.sh' -not -path 'apps/mobile/ios/Flutter/ephemeral/*' \
        -not -path 'apps/mobile/ios/Runner/GeneratedPluginRegistrant.*' 2>/dev/null || true
      for f in Makefile starter.mk .env.example .gitignore docs/starter.md .github/workflows/app-ci.yml .github/dependabot.yml; do
        [[ -e "$f" ]] && echo "$f"
      done
      find .docs/features -name 'starter-*.md' 2>/dev/null || true
    } | sort | without_ignored )
}
same_files() { # <rendu> <attendu...>
  local dir="$1"; shift
  local got want
  got="$(actual_starter_files "$dir" | tr '\n' ' ')"
  want="$(printf '%s\n' "$@" | sed '/^$/d' | sort | tr '\n' ' ')"
  [[ "$got" == "$want" ]] || fail "$(basename "$dir") : chemins du code de départ
      obtenus : ${got:-<aucun>}
      attendus : ${want:-<aucun>}"
}
no_starter() { # <rendu>
  local got; got="$(actual_starter_files "$1" | tr '\n' ' ')"
  [[ -z "$got" ]] || fail "$(basename "$1") : code de départ rendu sans starter_code : $got"
  grep -qE '^starter_code_generated:' "$1/.copier-answers.yml" \
    && fail "$(basename "$1") : marqueur starter_code_generated écrit sans code de départ"
  return 0
}
backs="$(yq -r '.back_tech.choices[]' "$repo_root/copier.yml" | grep -vx none)"
# Backs dont le socle est livré : leur Makefile n'est plus le provisoire du moteur.
delivered_back() { ! grep -q 'no \$@ step yet' "$repo_root/template/apps/{% if back_tech == '$1' %}api{% endif %}/Makefile"; }
# stub_back <projet> : bouchon du moteur à la place du Makefile d'un back livré
# (mêmes cibles, même ligne STARTER_TECH, aucun outil de la techno requis).
stub_back() {
  local tech
  tech="$(sed -n 's/^STARTER_TECH := //p' "$1/apps/api/Makefile")"
  printf '%s\n' "# apps/api — bouchon du moteur (tests/unit/test-starter-engine.sh)" "STARTER_TECH := $tech" "" \
    ".PHONY: lint test build audit dev migrate conformance remove-example" "" \
    "lint test build audit dev migrate remove-example:" \
    "	@echo \"apps/api (\$(STARTER_TECH)): no \$@ step yet, the Go starter is not delivered\"" "" \
    "conformance:" \
    "	@echo \"apps/api (\$(STARTER_TECH)): conformance profile \$(CONFORMANCE_PROFILE)\"" > "$1/apps/api/Makefile"
}
delivered_front() { # <techno>
  local dir="apps/{% if front_tech == '$1' %}mobile{% endif %}"
  [[ "$1" == react ]] && dir="apps/{% if front_tech == 'react' %}web{% endif %}"
  ! grep -q 'no \$@ step yet' "$repo_root/template/$dir/Makefile"
}
# stub_front <projet> : bouchon du moteur à la place du Makefile d'un front livré et
# de la génération de son client (aucun Node requis ; le socle lui-même est éprouvé
# par tests/unit/test-starter-expo-app.sh).
stub_front() {
  local m tech
  for m in "$1/apps/mobile/Makefile" "$1/apps/web/Makefile"; do
    [[ -f "$m" ]] || continue
    grep -q 'no \$@ step yet' "$m" && continue
    tech="$(sed -n 's/^STARTER_TECH := //p' "$m")"
    printf '%s\n' "# bouchon du moteur (tests/unit/test-starter-engine.sh)" "STARTER_TECH := $tech" "" \
      ".PHONY: lint test build audit dev remove-example" "" \
      "lint test build audit dev remove-example:" \
      "	@echo \"front (\$(STARTER_TECH)): no \$@ step yet, the starter is not delivered\"" > "$m"
    printf '%s\n' "# bouchon du moteur" ".PHONY: generate check" "generate:" "	cp ../../apps/api/openapi.yaml openapi.yaml" "check:" \
      "	@cmp -s ../../apps/api/openapi.yaml openapi.yaml || { echo \"packages/api-client: out of date with apps/api/openapi.yaml, run 'make gen-client'\"; exit 1; }" \
      "	@echo \"packages/api-client: matches apps/api/openapi.yaml\"" > "$1/packages/api-client/Makefile"
  done
}
fronts="$(yq -r '.front_tech.choices[]' "$repo_root/copier.yml" | grep -vx none)"

echo "═══ GEN-1 : question starter_code ═══"
[[ "$(yq -r '.starter_code.type' "$repo_root/copier.yml")" == bool ]] || fail "starter_code n'est pas un booléen"
[[ "$(yq -r '.starter_code.default' "$repo_root/copier.yml")" == false ]] || fail "starter_code n'a pas false pour défaut"
render g1-none back_tech=none front_tech=none
[[ -z "$(answer "$tmp/g1-none" starter_code)" ]] || fail "g1-none : starter_code posée alors qu'aucune techno n'est choisie"
no_starter "$tmp/g1-none"
render g1-forced scope_profile=minimal starter_code=true
no_starter "$tmp/g1-forced"
for pair in go:none none:expo dotnet:react; do
  render "g1-${pair/:/-}" back_tech="${pair%%:*}" front_tech="${pair#*:}"
  [[ "$(answer "$tmp/g1-${pair/:/-}" starter_code)" == false ]] \
    || fail "g1-${pair/:/-} : starter_code absente ou différente de false"
  no_starter "$tmp/g1-${pair/:/-}"
done
ok "absente sans techno (même forcée), posée et à false dès qu'une techno est choisie, aucun code par défaut"

echo "═══ Matrice CI du gabarit + GEN-2 : chemins générés ═══"
matrix="$repo_root/.github/workflows/starters-matrix.yml"
[[ -f "$matrix" ]] || fail "workflow de matrice absent : .github/workflows/starters-matrix.yml"
want_entries="$( { for b in $backs; do for f in $fronts; do echo "$b:$f"; done; echo "$b:none"; done
                   for f in $fronts; do echo "none:$f"; done; } | sort | tr '\n' ' ')"
got_entries="$(yq -r '.jobs.starter.strategy.matrix.include[] | .back_tech + ":" + .front_tech' "$matrix" | sort | tr '\n' ' ')"
[[ "$got_entries" == "$want_entries" ]] || fail "matrice : entrées « $got_entries », attendues « $want_entries »"
yq -e '.on.schedule[0].cron' "$matrix" >/dev/null || fail "matrice : aucun passage planifié"
step_script="$(yq -r '.jobs.starter.steps[] | select(.id == "render-check") | .run' "$matrix")"
[[ -n "$step_script" && "$step_script" != null ]] || fail "matrice : étape render-check introuvable"
grep -q 'make -C "\$PROJECT_DIR" check' <<<"$step_script" || fail "matrice : l'étape ne lance pas make check"

# Le workflow rend depuis un dépôt git : candidate = arbre de travail courant,
# étiquetée v999.0.0, puis deux versions qui modifient des fichiers du code de départ. Elle
# ne contient que copier.yml et template/ (les étiquettes viennent du clone) : aucun autre
# fichier du dépôt ne peut changer le résultat, et le registre des tests longs les voit tous.
# maintenance.auto=false : sinon git regroupe les objets de la source après un commit,
# pendant que copier la clone (clone en échec au hasard).
tpl="$tmp/tpl"
git clone -q -c maintenance.auto=false --no-checkout "$repo_root" "$tpl" 2>"$tmp/clone.log" || { cat "$tmp/clone.log"; fail "clone de la source échoué"; }
cp -R "$src/copier.yml" "$src/template" "$tpl/"
gitc() { git -C "$tpl" -c user.email=t@t -c user.name=t "$@"; }
gitc add -A -f
gitc commit -qm "candidate" --allow-empty >/dev/null
gitc tag v999.0.0

# Lancement à vide : la liste exacte des entrées, sans rendu.
dry_list=""
while IFS=: read -r b f; do
  out="$(cd "$tmp" && BACK_TECH="$b" FRONT_TECH="$f" TEMPLATE_SRC="$tpl" PROJECT_DIR="$tmp/dry-$b-$f" DRY_RUN=1 \
    bash -euo pipefail -c "$step_script")" || fail "matrice : lancement à vide de $b × $f en échec"
  [[ ! -e "$tmp/dry-$b-$f" ]] || fail "matrice : le lancement à vide a rendu $b × $f"
  dry_list="$dry_list$(grep -o "back_tech=$b front_tech=$f" <<<"$out" | sed -n 1p)|"
done < <(yq -r '.jobs.starter.strategy.matrix.include[] | .back_tech + ":" + .front_tech' "$matrix")
[[ "$(tr '|' '\n' <<<"$dry_list" | sed '/^$/d' | wc -l | tr -d ' ')" -eq "$(wc -w <<<"$want_entries" | tr -d ' ')" ]] \
  || fail "matrice : le lancement à vide ne liste pas toutes les entrées"
ok "matrice : $(wc -w <<<"$want_entries" | tr -d ' ') entrées (paires, back seul, front seul), listées à vide sans rendu"

# Lancement réel : chaque entrée rend le projet et passe make check (sans lecteur
# YAML : rendu seul, sans make) ; GEN-2 vérifié sur ces rendus mêmes.
t_matrix_start=$(date +%s)
live_matrix=0
if [[ "${AIC_STARTER_LIVE:-0}" == 1 && "${AIC_STARTER_LIVE_MATRIX:-1}" == 1 && "$has_docker" -eq 1 ]]; then
  live_matrix=1
  # Projet Compose et ports propres à ce test : aucun conflit avec un autre projet.
  pg_port="$(python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')"
  export COMPOSE_PROJECT_NAME="aic-engine-$$" POSTGRES_PORT="$pg_port"
  export TEST_DATABASE_URL="postgres://app:dev-only-postgres@localhost:$pg_port/app_test?sslmode=disable"
  export DATABASE_URL="postgres://app:dev-only-postgres@localhost:$pg_port/app?sslmode=disable"
fi
matrix_entry() { # <back> <front>
  local b="$1" f="$2" pd app_dir
  pd="$tmp/m-$b-$f"
  if [[ "$live_matrix" -eq 0 ]] && { { [[ "$b" != none ]] && delivered_back "$b"; } || { [[ "$f" != none ]] && delivered_front "$f"; }; }; then
    # Back ou front livré sans volet réel : même rendu que l'étape, puis la mécanique sur le bouchon.
    copier copy --defaults --trust --vcs-ref=HEAD --data project_name=starter-matrix --data scope_profile=fullstack \
      --data back_tech="$b" --data front_tech="$f" --data starter_code=true "$tpl" "$pd" >"$tmp/m-$b-$f.log" 2>&1 \
      || { tail -30 "$tmp/m-$b-$f.log"; fail "matrice : $b × $f, rendu en échec"; }
    if [[ "$b" != none ]] && delivered_back "$b"; then stub_back "$pd"; fi
    stub_front "$pd"
    if [[ "$has_yaml_reader" -eq 1 ]]; then
      { make -C "$pd" check && make -C "$pd" gen-client && make -C "$pd" check; } >>"$tmp/m-$b-$f.log" 2>&1 \
        || { tail -30 "$tmp/m-$b-$f.log"; fail "matrice : $b × $f, make check (bouchon du socle livré) en échec"; }
      echo "  ⏭️  matrice : $b × $f, make check réel du socle livré sauté (AIC_STARTER_LIVE=1, AIC_STARTER_LIVE_MATRIX=1 et Docker requis)"
    else
      echo "  ⏭️  matrice : $b × $f, make check sauté (aucun lecteur YAML : yq mikefarah v4 récent ou Docker)"
    fi
  elif [[ "$has_yaml_reader" -eq 0 ]]; then
    # Même rendu que l'étape, sans les make : ils ont besoin du lecteur YAML.
    copier copy --defaults --trust --vcs-ref=HEAD --data project_name=starter-matrix --data scope_profile=fullstack \
      --data back_tech="$b" --data front_tech="$f" --data starter_code=true "$tpl" "$pd" >"$tmp/m-$b-$f.log" 2>&1 \
      || { tail -30 "$tmp/m-$b-$f.log"; fail "matrice : $b × $f, rendu en échec"; }
    echo "  ⏭️  matrice : $b × $f, make check sauté (aucun lecteur YAML : yq mikefarah v4 récent ou Docker)"
  else
    ( cd "$tmp" && BACK_TECH="$b" FRONT_TECH="$f" TEMPLATE_SRC="$tpl" PROJECT_DIR="$pd" DRY_RUN=0 \
        bash -euo pipefail -c "$step_script" ) >"$tmp/m-$b-$f.log" 2>&1 \
      || { grep -E '^FAIL ' "$tmp/m-$b-$f.log" >&2 || true; tail -30 "$tmp/m-$b-$f.log"
           fail "matrice : $b × $f, rendu ou make check en échec"; }
  fi
  same_files "$pd" $(expected_starter_files "$b" "$f" yes back front)
  if [[ "$b" != none ]]; then
    grep -qx "STARTER_TECH := $b" "$pd/apps/api/Makefile" || fail "m-$b-$f : apps/api n'est pas le dossier de la techno $b"
  fi
  if [[ "$f" != none ]]; then
    app_dir=apps/mobile; [[ "$f" == react ]] && app_dir=apps/web
    grep -qx "STARTER_TECH := $f" "$pd/$app_dir/Makefile" || fail "m-$b-$f : $app_dir n'est pas le dossier de la techno $f"
    cmp -s "$pd/apps/api/openapi.yaml" "$pd/packages/api-client/openapi.yaml" \
      || fail "m-$b-$f : packages/api-client n'est pas généré depuis apps/api/openapi.yaml"
  fi
  [[ "$(answer "$pd" starter_code)" == true ]] || fail "m-$b-$f : réponse starter_code non conservée"
  grep -qx 'starter_code_generated: true' "$pd/.copier-answers.yml" || fail "m-$b-$f : marqueur de génération absent"
  return 0
}
# Entrées indépendantes : en parallèle, sauf avec les services réels, qui partagent
# le projet Compose et les ports de ce test.
while IFS=: read -r b f; do
  if [[ "$live_matrix" -eq 1 ]]; then
    [[ "$b" == none ]] || live_projects+=("$tmp/m-$b-$f")
    matrix_entry "$b" "$f"
  else
    par_run "m-$b-$f" matrix_entry "$b" "$f"
  fi
done < <(yq -r '.jobs.starter.strategy.matrix.include[] | .back_tech + ":" + .front_tech' "$matrix")
par_wait || exit 1
t_matrix=$(( $(date +%s) - t_matrix_start ))
# La mécanique du moteur (GEN-4 à GEN-9) s'éprouve sur le bouchon des backs livrés.
unset COMPOSE_PROJECT_NAME POSTGRES_PORT TEST_DATABASE_URL DATABASE_URL
for pd in "$tmp"/m-*; do
  if [[ -f "$pd/apps/api/Makefile" ]] && ! grep -q 'no \$@ step yet' "$pd/apps/api/Makefile"; then stub_back "$pd"; fi
  stub_front "$pd"
done
if [[ "$has_yaml_reader" -eq 1 ]]; then
  ok "GEN-2 : chaque entrée rend exactement ses chemins (techno du dossier vérifiée), make check, gen-client, make check verts (${t_matrix}s pour la matrice)"
else
  ok "GEN-2 : chaque entrée rend exactement ses chemins (techno du dossier vérifiée) ; make check non lancé (${t_matrix}s pour la matrice)"
fi

for pair in go:none none:react python:flutter; do
  n="g2-off-${pair/:/-}"
  render "$n" back_tech="${pair%%:*}" front_tech="${pair#*:}" starter_code=false
  no_starter "$tmp/$n"
done
ok "GEN-2 : sans starter_code, aucun chemin du code de départ (back seul, front seul, paire)"

# Front seul : contrat seul dans apps/api, client généré, gen-client puis check.
for f in $fronts; do
  pd="$tmp/m-none-$f"
  [[ -f "$pd/apps/api/openapi.yaml" && ! -e "$pd/apps/api/Makefile" ]] || fail "m-none-$f : apps/api doit porter le contrat seul"
  [[ "$has_yaml_reader" -eq 1 ]] || continue
  make -s -C "$pd" gen-client >/dev/null || fail "m-none-$f : make gen-client en échec"
  make -s -C "$pd" check >/dev/null || fail "m-none-$f : make check en échec après gen-client"
done
if [[ "$has_yaml_reader" -eq 1 ]]; then
  ok "GEN-2 : front seul = apps/api/openapi.yaml sans code back + packages/api-client ; gen-client et check verts"
else
  ok "GEN-2 : front seul = apps/api/openapi.yaml sans code back + packages/api-client"
  echo "  ⏭️  GEN-2 : front seul, gen-client et make check sautés (aucun lecteur YAML : yq mikefarah v4 récent ou Docker)"
fi

echo "═══ GEN-4 : fichiers de code copiés tels quels ═══"
# Rendu neuf : les rendus de la matrice portent le bouchon du back livré.
render g4-go-expo back_tech=go front_tech=expo starter_code=true
pd="$tmp/g4-go-expo"
verbatim=0
while IFS= read -r -d '' srcf; do
  rel="${srcf#"$src/template/"}"
  case "$rel" in *.jinja) continue ;; esac
  out_rel="$(sed -E "s#\{% if back_tech == 'go' %\}([^{]*)\{% endif %\}#\1#g; s#\{% if front_tech == 'expo' %\}([^{]*)\{% endif %\}#\1#g" <<<"$rel")"
  [[ "$out_rel" == *'{%'* ]] && continue   # dossier d'une autre techno
  [[ -f "$pd/$out_rel" ]] || fail "GEN-4 : $out_rel non rendu pour go × expo"
  cmp -s "$srcf" "$pd/$out_rel" || fail "GEN-4 : $out_rel n'est pas une copie octet pour octet de $rel"
  verbatim=$((verbatim + 1))
done < <(find "$src/template/apps" "$src/template/packages" "$src/template/infra" \
           "$src/template/Makefile" "$src/template/starter.mk" "$src/template/.env.example" "$src/template/.gitignore" \
           "$src/template/.github/workflows/app-ci.yml" "$src/template/.github/dependabot.yml" -type f -print0)
[[ "$verbatim" -ge 8 ]] || fail "GEN-4 : trop peu de fichiers de code comparés ($verbatim)"
# Lecture séparée par NUL : les dossiers de techno portent des espaces ({% if … %}).
while IFS= read -r -d '' f; do
  grep -q 'project_name' "$f" || fail "GEN-4 : ${f#"$src/"} est un gabarit sans porter le nom du projet"
done < <(find "$src/template/apps" "$src/template/packages" "$src/template/infra" -name '*.jinja' -print0 2>/dev/null)
for f in Makefile starter.mk .env.example .gitignore .github/workflows/app-ci.yml .github/dependabot.yml; do
  [[ ! -e "$src/template/$f.jinja" ]] || fail "GEN-4 : $f est un gabarit Jinja (il ne porte pas le nom du projet)"
done
ok "GEN-4 : $verbatim fichiers de code identiques octet pour octet ; aucun gabarit de code sans le nom du projet"

echo "═══ GEN-5 : Makefile racine ═══"
pd="$tmp/m-go-expo"
if [[ "$has_yaml_reader" -eq 1 ]]; then
for target in dev check test lint build migrate gen-client remove-example; do
  make -n -C "$pd" "$target" >"$tmp/make-n-$target.log" 2>&1 || { cat "$tmp/make-n-$target.log"; fail "GEN-5 : make -n $target en échec"; }
done
# Le contrat de référence (core/starter-api-contract) déclare /v1/notes : profil full.
[[ "$(make -s -C "$pd" conformance-profile)" == full ]] || fail "GEN-5 : profil déduit du contrat de référence (avec /v1/notes) ≠ full"
[[ "$(CONFORMANCE_PROFILE=core make -s -C "$pd" conformance-profile)" == core ]] || fail "GEN-5 : CONFORMANCE_PROFILE=core fourni ignoré"
make -s -C "$pd" check >"$tmp/check-go-expo.log" 2>&1 || { cat "$tmp/check-go-expo.log"; fail "GEN-5 : make check rouge sur un rendu neuf"; }
grep -q 'conformance profile full' "$tmp/check-go-expo.log" || fail "GEN-5 : make check ne transmet pas le profil déduit à la conformité"

# Profil core : le contrat sans le module notes (variante de make remove-example) ;
# une valeur explicite l'emporte.
notes="$tmp/m-go-react"
yq -i 'del(.paths["/v1/notes"]) | del(.paths["/v1/notes/{id}"])' "$notes/apps/api/openapi.yaml"
[[ "$(make -s -C "$notes" conformance-profile)" == core ]] || fail "GEN-5 : profil déduit d'un contrat sans /v1/notes ≠ core"
[[ "$(make -s -C "$notes" conformance-profile CONFORMANCE_PROFILE=full)" == full ]] || fail "GEN-5 : CONFORMANCE_PROFILE=full fourni ignoré"
# Profil lu par un vrai analyseur YAML (yq v4) : clé exacte /v1/notes dans la
# table paths, alias et fusions résolus. Un contrat que yq ne sait pas ouvrir, ou
# qui n'est pas une table avec une table paths, n'est jamais deviné : refus
# explicite qui exige CONFORMANCE_PROFILE. « refus » = code non nul et message qui
# nomme la variable. Les attentes sont la vérité YAML de chaque contrat.
prof="$tmp/profile"; cp -R "$tmp/m-go-none" "$prof"
profile_of() { # <contrat> [arguments make...]
  local contract="$1" out rc=0; shift
  printf '%b' "$contract" > "$prof/apps/api/openapi.yaml"
  out="$(make -s -C "$prof" conformance-profile "$@" 2>&1)" || rc=$?
  if [[ "$rc" -ne 0 ]]; then
    grep -q 'CONFORMANCE_PROFILE' <<<"$out" && echo refus || echo "erreur-sans-message"
  else
    echo "$out"
  fi
}
for case in \
  "full|openapi: 3.1.0\n\"paths\":\n  /v1/notes:\n    get: {}\n" \
  "full|{openapi: 3.1.0, info: {title: API, version: 0.1.0}, paths: {/v1/notes: {get: {}}}}\n" \
  "core|openapi: 3.1.0\npaths:\n  /healthz:\n    get:\n      description: |\n        Former routes:\n        /v1/notes: moved elsewhere\n      responses: {}\n" \
  "core|openapi: 3.1.0\ninfo:\n  description: |\n    /v1/notes: not a route here\npaths:\n  /healthz: {}\n" \
  "full|openapi: 3.1.0\npaths:\n  '/v1/notes':\n    get: {}\n" \
  "full|openapi: 3.1.0\npaths:\n  \"/v1/notes\": {}\n" \
  "full|openapi: 3.1.0\npaths:\n\n  # routes\n  /v1/notes:  # list\n    get: {}\n" \
  "core|openapi: 3.1.0\npaths:\n  /v1/notes/{id}: {}\n  /v1/notes-archive: {}\n" \
  "core|openapi: 3.1.0\ninfo:\n  description: \"see /v1/notes: soon\"\npaths:\n  /healthz: {}\n" \
  "core|openapi: 3.1.0\npaths:\n  /healthz: {}\nwebhooks:\n  /v1/notes: {}\n" \
  "core|openapi: 3.1.0\nwebhooks:\n  ping: {}\n" \
  "full|openapi: 3.1.0\npaths: { /v1/notes: {} }\n" \
  "core|openapi: 3.1.0\npaths: &routes\n  /healthz: {}\n" \
  "full|  openapi: 3.1.0\n  info:\n    title: API\n    version: 0.1.0\n  paths:\n    /v1/notes: {}\n" \
  "full|openapi: 3.1.0\nx-common: &common\n  paths:\n    /v1/notes: {}\n<<: *common\n" \
  "full|\0357\0273\0277paths:\n  /v1/notes: {}\n" \
  "full|---\nopenapi: 3.1.0\npaths:\n  /v1/notes: {}\n" \
  "core|openapi: 3.1.0\npaths:\n  /healthz: {get: {},\n  /v1/notes: {}}\n" \
  "core|openapi: 3.1.0\ninfo: {title: API,\nversion: 0.1.0}\npaths:\n  /healthz: {}\n" \
  "core|openapi: 3.1.0\npaths:\n  /healthz: \"text\n  /v1/notes: x\"\n" \
  "core|openapi: 3.1.0\ninfo: {title: API, version: 0.1.0}\npaths:\n  x-example: &example {\n  /v1/notes: {}\n    }\n  /healthz: {}\n" \
  "core|openapi: 3.1.0\ninfo: {title: API, version: 0.1.0}\npaths:\n  x-example: !!map {\n  /v1/notes: {}\n    }\n  /healthz: {}\n" \
  "core|openapi: 3.1.0\ninfo: {title: API, version: 0.1.0}\npaths:\n  x-description: \"texte \\\\\"\n  /v1/notes: texte\n    fin\"\n  /healthz: {}\n" \
  "core|openapi: 3.1.0\npaths:\n  x-d: 'it''s\n  /v1/notes: x\n    end'\n  /healthz: {}\n" \
  "core|openapi: 3.1.0\nx-note: see {id} and it's fine\npaths:\n  /healthz: {get: {summary: \"a {b}\"}}\n" \
  "core|openapi: 3.1.0\r\npaths:\r\n  /healthz: {}\r\n" \
  "refus|openapi: 3.1.0\npaths:\n  <<: *shared\n  /healthz: {}\n" \
  "refus|openapi: 3.1.0\n<<: *base\npaths:\n  /healthz: {}\n" \
  "refus|  openapi: 3.1.0\npaths:\n  /v1/notes: {}\n" \
  "refus|openapi: 3.1.0\npaths:\n  /healthz: {}\n---\npaths:\n  /v1/notes: {}\n" \
  "refus|openapi: 3.1.0\npaths:\n\t/v1/notes: {}\n" \
  "refus|openapi: 3.1.0\npaths:\n  - /v1/notes\n" \
  "refus|openapi: [unclosed\n" \
  "full|openapi: 3.1.0\nx-base: &base\n  paths: {/healthz: {}}\npaths: {/v1/notes: {}}\n<<: *base\n" \
  "full|openapi: 3.1.0\nx-base: &base\n  paths: {/healthz: {}}\n<<: *base\npaths: {/v1/notes: {}}\n" \
  "core|openapi: 3.1.0\nx-base: &base\n  paths: {/v1/notes: {}}\npaths: {/healthz: {}}\n<<: *base\n" \
  "core|openapi: 3.1.0\nx-base: &base\n  paths: {/v1/notes: {}}\n<<: *base\npaths: {/healthz: {}}\n" \
  "refus|openapi: 3.1.0\npaths: null\n" \
  "refus|openapi: 3.1.0\npaths: false\n" \
  "refus|openapi: 3.1.0\npaths:\n" \
  "refus|openapi: 3.1.0\ninfo: {title: API, version: 0.1.0}\npaths: {/v1/notes: {}}\npaths: {/healthz: {}}\n" \
  "refus|openapi: 3.1.0\npaths: {/healthz: {}}\npaths: {/v1/notes: {}}\n" \
  "refus|openapi: 3.1.0\npaths:\n  /healthz: {}\n  /healthz: {}\n" \
  "refus|openapi: 3.1.0\ninfo:\n  title: A\n  title: B\npaths:\n  /v1/notes: {}\n" \
  "full|openapi: 3.1.0\nx-a: &a {get: {}}\npaths:\n  /v1/notes: *a\n  /healthz: *a\n" \
  "refus|openapi: 3.1.0\ninfo: {title: API, version: 0.1.0}\n&p paths: {/v1/notes: {}}\n*p: {/healthz: {}}\n" \
  "refus|openapi: 3.1.0\n&p paths: {/healthz: {}}\n*p: {/v1/notes: {}}\n" \
  "refus|openapi: 3.1.0\npaths:\n  &k /v1/notes: {}\n  *k : {}\n" \
  "refus|openapi: 3.1.0\n&p paths: {/v1/notes: {}}\n" \
  "refus|"; do
  want="${case%%|*}"; got="$(profile_of "${case#*|}")"
  [[ "$got" == "$want" ]] || fail "GEN-5 : profil « $got » au lieu de « $want » pour le contrat : ${case#*|}"
done
# Valeur fournie : l'emporte sur un contrat illisible ; invalide, elle est refusée.
broken='openapi: 3.1.0\n<<: *base\npaths:\n  /v1/notes: {}\n'
[[ "$(profile_of "$broken" CONFORMANCE_PROFILE=full)" == full ]] || fail "GEN-5 : CONFORMANCE_PROFILE=full ignoré sur un contrat illisible"
[[ "$(profile_of "openapi: 3.1.0\npaths:\n  /healthz: {}\n" CONFORMANCE_PROFILE=bogus)" == refus ]] || fail "GEN-5 : CONFORMANCE_PROFILE invalide accepté"
# Aucun lecteur YAML : refus explicite, jamais un profil deviné.
notes_contract='openapi: 3.1.0\npaths:\n  /v1/notes: {}\n'
[[ "$(profile_of "$notes_contract" STARTER_YQ=none)" == refus ]] || fail "GEN-5 : profil deviné sans lecteur YAML"
# Sans yq v4 local, le lecteur passe par l'image Docker figée : un faux docker en
# tête du PATH enregistre l'appel et le relaie au vrai yq (aucun réseau requis).
real_yq="$(command -v yq)"; fakebin="$tmp/fakebin"; mkdir -p "$fakebin"
printf '#!/bin/sh\necho "yq 3.4.3"\n' > "$fakebin/yq"
printf '#!/bin/sh\nif [ "$1" = info ]; then exit 0; fi\necho "$*" > "%s/docker-args"\nshift 4\nexec "%s" "$@"\n' "$tmp" "$real_yq" > "$fakebin/docker"
chmod +x "$fakebin/yq" "$fakebin/docker"
printf '%b' "$notes_contract" > "$prof/apps/api/openapi.yaml"
[[ "$(PATH="$fakebin:$PATH" make -s -C "$prof" conformance-profile)" == full ]] || fail "GEN-5 : la lecture par Docker ne donne pas full"
image="$(sed -n 's/^STARTER_YQ_IMAGE *:= *//p' "$prof/starter.mk")"
[[ "$image" =~ ^mikefarah/yq:4\.[0-9]+\.[0-9]+$ ]] || fail "GEN-5 : image yq non figée ($image)"
grep -q "^run --rm -i $image " "$tmp/docker-args" || fail "GEN-5 : le lecteur n'appelle pas l'image Docker figée ($(cat "$tmp/docker-args"))"
# Repli Docker réel, sans yq local utilisable : image figée téléchargée au besoin.
# Obligatoire avec AIC_STARTER_REQUIRE_TOOLS=1 (CI) ; sinon fait avec AIC_STARTER_LIVE=1.
pull_image() { # <image> : téléchargement borné à deux minutes
  docker image inspect "$1" >/dev/null 2>&1 && return 0
  docker pull -q "$1" >/dev/null 2>&1 & local pid=$! i
  for i in $(seq 1 60); do
    kill -0 "$pid" 2>/dev/null || { wait "$pid"; return $?; }
    sleep 2
  done
  kill "$pid" 2>/dev/null; return 1
}
if [[ "$has_docker" -eq 1 && ( "$require" == 1 || "${AIC_STARTER_LIVE:-0}" == 1 ) ]]; then
  if pull_image "$image"; then
    nolocal="$tmp/nolocal-yq"; mkdir -p "$nolocal"; cp "$fakebin/yq" "$nolocal/yq"
    for case in "full|$notes_contract" "core|openapi: 3.1.0\npaths:\n  /healthz: {}\n" \
                "full|openapi: 3.1.0\nx-base: &base\n  paths: {/healthz: {}}\npaths: {/v1/notes: {}}\n<<: *base\n" \
                "refus|$broken" "refus|openapi: 3.1.0\npaths: null\n" \
                "refus|openapi: 3.1.0\npaths: {/healthz: {}}\npaths: {/v1/notes: {}}\n" \
                "refus|openapi: 3.1.0\n&p paths: {/healthz: {}}\n*p: {/v1/notes: {}}\n"; do
      want="${case%%|*}"; got="$(PATH="$nolocal:$PATH" profile_of "${case#*|}")"
      [[ "$got" == "$want" ]] || fail "GEN-5 : repli Docker réel ($image) : « $got » au lieu de « $want » pour ${case#*|}"
    done
    cp "$src/template/apps/api/openapi.yaml" "$prof/apps/api/openapi.yaml"
    PATH="$nolocal:$PATH" make -C "$prof" check >"$tmp/docker-yq-check.log" 2>&1 \
      || { tail -20 "$tmp/docker-yq-check.log"; fail "GEN-5 : make check rouge avec le repli Docker réel"; }
    grep -q 'apps/api (go): conformance profile full' "$tmp/docker-yq-check.log" || fail "GEN-5 : le repli Docker réel ne transmet pas le profil"
    echo "  ✓ GEN-5 : repli Docker réel ($image), sans yq local : profils, fusion, refus et make check vert"
  elif [[ "$require" == 1 ]]; then
    fail "GEN-5 : image $image indisponible (AIC_STARTER_REQUIRE_TOOLS=1)"
  else
    echo "  ⏭️  GEN-5 : repli Docker réel sauté (image $image indisponible)"
  fi
fi
# make check s'arrête avant la conformité sur un contrat illisible sans profil
# fourni ; avec un profil fourni, la conformité le reçoit, et make check reste
# rouge parce que le linter du contrat (core/starter-api-contract) refuse un
# contrat qui n'est pas un OpenAPI 3.1 valide.
for unreadable in "$broken" 'openapi: 3.1.0\npaths:\n\t/v1/notes: {}\n'; do
  printf '%b' "$unreadable" > "$prof/apps/api/openapi.yaml"
  rc=0; make -C "$prof" check >"$tmp/prof-check.log" 2>&1 || rc=$?
  [[ "$rc" -ne 0 ]] && grep -q 'CONFORMANCE_PROFILE' "$tmp/prof-check.log" || fail "GEN-5 : make check devine un profil sur un contrat illisible : $unreadable"
  grep -q 'apps/api (go): conformance profile' "$tmp/prof-check.log" && fail "GEN-5 : la conformité a reçu un profil deviné : $unreadable"
  make -C "$prof" conformance CONFORMANCE_PROFILE=full >"$tmp/prof-check2.log" 2>&1 || { tail -20 "$tmp/prof-check2.log"; fail "GEN-5 : conformité rouge avec un profil fourni"; }
  grep -q 'apps/api (go): conformance profile full' "$tmp/prof-check2.log" || fail "GEN-5 : le profil fourni n'atteint pas la conformité"
  rc=0; make -C "$prof" check CONFORMANCE_PROFILE=full >"$tmp/prof-check3.log" 2>&1 || rc=$?
  [[ "$rc" -ne 0 ]] && grep -q '^FAIL CTR-1 ' "$tmp/prof-check3.log" || fail "GEN-5 : make check vert sur un contrat illisible (linter du contrat contourné)"
done

# Témoin de dérive du contrat : contrat modifié sans régénération ⇒ check rouge.
if make -s -C "$notes" check >"$tmp/drift.log" 2>&1; then fail "GEN-5 : contrat modifié sans régénérer le client, make check reste vert"; fi
grep -q "make gen-client" "$tmp/drift.log" || fail "GEN-5 : l'échec de dérive n'indique pas make gen-client"
make -s -C "$notes" gen-client >/dev/null && make -s -C "$notes" check >/dev/null || fail "GEN-5 : check rouge après gen-client"

# Témoin d'arrêt : première étape volontairement en échec.
wit="$tmp/m-dotnet-react"
printf 'STARTER_TECH := witness\nlint:\n\t@echo "witness: lint fails"; exit 7\ntest build audit conformance migrate dev remove-example:\n\t@touch ../../witness-$@\n' \
  > "$wit/apps/api/Makefile"
rc=0; make -C "$wit" check >"$tmp/witness.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] || fail "GEN-5 : make check vert malgré une première étape en échec"
grep -q 'witness: lint fails' "$tmp/witness.log" || fail "GEN-5 : l'étape témoin n'a pas tourné"
ls "$wit"/witness-* >/dev/null 2>&1 && fail "GEN-5 : make check a continué après le premier échec"
grep -qE 'apps/web \(react\)|front \(react\)|==> apps/web: make' "$tmp/witness.log" && fail "GEN-5 : make check a lancé le front après l'échec du back"

# remove-example n'écrit aucun profil ; back seul : ni client, ni erreur.
before="$(cd "$pd" && find . -type f -not -path './.git/*' | sort | cksum)"
make -s -C "$pd" remove-example >/dev/null || fail "GEN-5 : make remove-example en échec"
after="$(cd "$pd" && find . -type f -not -path './.git/*' | sort | cksum)"
[[ "$before" == "$after" ]] || fail "GEN-5 : make remove-example a créé ou retiré un fichier sur le socle vide"
# La suite (infra/conformance) lit la variable ; la configuration ne la fixe jamais.
grep -rq --exclude-dir=conformance 'CONFORMANCE_PROFILE' "$pd/.env.example" "$pd/infra" && fail "GEN-5 : un profil de conformité est écrit dans la configuration"
grep -rqE '^[[:space:]]*(export[[:space:]]+)?CONFORMANCE_PROFILE[[:space:]]*[:?+]?=' "$pd/infra/conformance" && fail "GEN-5 : la suite fixe un profil de conformité"
make -s -C "$tmp/m-go-none" gen-client >/dev/null || fail "GEN-5 : gen-client en échec sur un back seul"
[[ ! -e "$tmp/m-go-none/packages" ]] || fail "GEN-5 : gen-client a créé un client sur un back seul"
# Services Compose propres au projet : nom du dossier, COMPOSE_PROJECT_NAME prioritaire.
cp_name="$(make -s -C "$pd" compose-project)"
[[ "$cp_name" =~ ^m-go-expo-[0-9]+$ ]] || fail "GEN-5 : nom de projet Compose inattendu ($cp_name)"
make -n -C "$pd" infra-up | gq -- "docker compose -p $cp_name " || fail "GEN-5 : infra-up n'isole pas le projet Compose"
make -n -C "$pd" infra-down | gq -- "docker compose -p $cp_name " || fail "GEN-5 : infra-down ne vise pas le projet Compose du projet"
COMPOSE_PROJECT_NAME=other make -n -C "$pd" infra-up | gq -- "-p other " || fail "GEN-5 : COMPOSE_PROJECT_NAME ignoré"
# Nom de dossier qui commence par un caractère refusé par Compose.
for odd in .proj _proj; do
  mkdir -p "$tmp/odd"; cp -R "$tmp/m-go-none" "$tmp/odd/$odd"
  oname="$(make -s -C "$tmp/odd/$odd" compose-project)"
  [[ "$oname" =~ ^[a-z0-9][a-z0-9_-]*$ ]] || fail "GEN-5 : nom Compose invalide pour le dossier $odd ($oname)"
  if [[ "$has_docker" -eq 1 ]]; then
    docker compose -p "$oname" --env-file "$tmp/odd/$odd/.env.example" -f "$tmp/odd/$odd/infra/compose.yaml" config -q \
      || fail "GEN-5 : Compose refuse le nom calculé pour le dossier $odd"
  fi
done
mkdir -p "$tmp/homonym-1" "$tmp/homonym-2"
cp -R "$tmp/m-go-none" "$tmp/homonym-1/proj"; cp -R "$tmp/m-go-none" "$tmp/homonym-2/proj"
[[ "$(make -s -C "$tmp/homonym-1/proj" compose-project)" != "$(make -s -C "$tmp/homonym-2/proj" compose-project)" ]] \
  || fail "GEN-5 : deux dossiers homonymes partagent le même projet Compose"
# Garde .env : dans un dépôt git dont le .gitignore ne l'ignore pas, check refuse.
eg="$tmp/m-python-react"
( cd "$eg" && git init -q && printf 'node_modules/\n' > .gitignore && git add -A && git -c user.email=t@t -c user.name=t commit -qm init )
rc=0; make -C "$eg" check >"$tmp/envguard.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] && grep -q 'env-guard: .env is not ignored' "$tmp/envguard.log" || fail "GEN-5 : make check accepte un .env que git versionnerait"
grep -q 'apps/api (python)' "$tmp/envguard.log" && fail "GEN-5 : make check a continué après le refus du garde .env"
printf '.env\n.env.*\n!.env.example\n' >> "$eg/.gitignore"
make -s -C "$eg" check >"$tmp/envguard2.log" 2>&1 || { cat "$tmp/envguard2.log"; fail "GEN-5 : make check rouge une fois .env ignoré"; }
ok "GEN-5 : huit cibles en make -n, check vert puis témoin d'arrêt (code $rc), profil core/full déduit et valeur fournie prioritaire, dérive détectée, garde .env (témoin), projet Compose par dossier"
else
  echo "  ⏭️  GEN-5 : Makefile racine sauté (make check, conformance et profil lisent le contrat avec un lecteur YAML : yq mikefarah v4 récent ou Docker)"
fi

echo "═══ GEN-6 : infra/compose.yaml ═══"
compose="$pd/infra/compose.yaml"
for svc in postgres idp; do
  yq -e ".services.$svc" "$compose" >/dev/null || fail "GEN-6 : service $svc absent"
  img="$(yq -r ".services.$svc.image" "$compose")"
  [[ "$img" =~ :[0-9]+(\.[0-9]+)+(-[a-z0-9]+)?$ ]] || fail "GEN-6 : image $svc non figée ($img)"
  yq -e ".services.$svc.healthcheck.test" "$compose" >/dev/null || fail "GEN-6 : $svc sans contrôle de santé"
done
yq -r '.services.postgres.volumes[]' "$compose" | gq '^\./postgres/init:/docker-entrypoint-initdb.d' || fail "GEN-6 : données d'initialisation PostgreSQL non montées"
yq -r '.services.idp.volumes[]' "$compose" | gq '^\./idp:/opt/keycloak/data/import' || fail "GEN-6 : royaume d'essai non monté"
yq -r '.services.idp.command[]' "$compose" | gq -x -- '--import-realm' || fail "GEN-6 : royaume d'essai non importé au démarrage"
realm="$pd/infra/idp/realm-app.json"
jq -e '.realm == "app" and ([.roles.realm[].name] | index("user") and index("admin"))' "$realm" >/dev/null || fail "GEN-6 : rôles d'essai absents"
jq -e '[.users[] | select(.enabled and (.realmRoles | length > 0))] | length >= 2' "$realm" >/dev/null || fail "GEN-6 : moins de deux utilisateurs d'essai"
jq -e '[.clients[] | select(.publicClient != true or .attributes["pkce.code.challenge.method"] != "S256")] | length == 0' "$realm" >/dev/null \
  || fail "GEN-6 : un client n'est pas public avec PKCE S256"
jq -e '[.. | objects | select(has("secret"))] | length == 0' "$realm" >/dev/null || fail "GEN-6 : secret client dans le royaume d'essai"
grep -qi 'create database' "$pd/infra/postgres/init/01-databases.sql" || fail "GEN-6 : base de test non créée à l'initialisation"

# Détecteur 1 : formats de jetons connus et identifiants qui ne sont pas des
# valeurs de développement (préfixe dev-only-).
scan_secrets() {
  local findings=""
  findings+="$(grep -rEnI -e '-----BEGIN [A-Z ]*PRIVATE KEY-----' -e '(AKIA|ASIA)[A-Z2-7]{16}' \
      -e 'gh[pousr]_[A-Za-z0-9]{20,}' -e 'xox[baprs]-[A-Za-z0-9-]{10,}' -e 'AIza[0-9A-Za-z_-]{35}' \
      -e 'sk_live_[0-9A-Za-z]{16,}' "$@" 2>/dev/null || true)"
  local line value
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    # Réglages Keycloak du royaume dont le nom contient « Token » mais dont la
    # valeur est un booléen ou un entier (core/starter-api-contract) : jamais un secret.
    [[ "$line" =~ \"(revokeRefreshToken|refreshTokenMaxReuse|accessTokenLifespan)\"[[:space:]]*:[[:space:]]*(true|false|[0-9]+),?$ ]] && continue
    value="$(sed -E 's/^[^:]*:[0-9]+:[^=:]*[=:][[:space:]]*//; s/[",[:space:]]*$//; s/^"//' <<<"$line")"
    value="${value#\$\{*:-}"
    [[ -z "$value" || "$value" == dev-only-* || "$value" == '${'* ]] || findings+=$'\n'"$line"
  # Heuristique « nom = valeur » réservée à la configuration : le code Go de la
  # suite de conformité (infra/conformance) manipule des jetons de test générés en
  # mémoire ; les motifs stricts ci-dessus et gitleaks le parcourent toujours.
  done < <(grep -rEniI --exclude='*.go' '(PASSWORD|SECRET|TOKEN|API_KEY|PRIVATE_KEY)[A-Z_]*["]?[[:space:]]*[:=]' "$@" 2>/dev/null || true)
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    [[ "$line" =~ ://[^:/@[:space:]]+:(dev-only-|\$\{)[^@]*@ ]] || findings+=$'\n'"$line"
  done < <(grep -rEnI '://[^:/@[:space:]]+:[^@[:space:]]+@' "$@" 2>/dev/null || true)
  while IFS= read -r value; do
    [[ "$value" == dev-only-* ]] || findings+=$'\n'"realm: mot de passe d'essai sans préfixe dev-only-"
  done < <(find "$@" -name '*.json' -exec jq -r '.users[]?.credentials[]?.value // empty' {} + 2>/dev/null || true)
  printf '%s' "$findings" | sed '/^$/d'
}
found="$(scan_secrets "$pd/infra" "$pd/.env.example")"
[[ -z "$found" ]] || fail "GEN-6 : valeur ressemblant à un secret réel :
$found"
witness_dir="$tmp/secret-witness"
mkdir -p "$witness_dir"
cp -R "$pd/infra" "$pd/.env.example" "$witness_dir/"
printf 'AWS_KEY_ID=%s%s\nPOSTGRES_PASSWORD=Sup3r-Pr0d-Passw0rd\n' AKIA Q7TZ3WXK5MPL2RYD >> "$witness_dir/.env.example"
printf -- '-----BEGIN %s-----\n' "RSA PRIVATE KEY" > "$witness_dir/infra/leak.pem"
found="$(scan_secrets "$witness_dir")"
for needle in 'AKIA' 'Sup3r-Pr0d' 'PRIVATE KEY'; do
  grep -q "$needle" <<<"$found" || fail "GEN-6 : témoin non détecté par le détecteur 1 ($needle)"
done
if [[ "$has_docker" -eq 1 ]]; then
  docker compose --env-file "$pd/.env.example" -f "$compose" config -q || fail "GEN-6 : docker compose config refuse infra/compose.yaml"
  gl_img="$(yq -r '.jobs.app.steps[] | select(.id == "secrets") | .run' "$pd/.github/workflows/app-ci.yml" | grep -oE 'zricethezav/gitleaks:v[0-9.]+')"
  docker run --rm -v "$pd/infra:/scan/infra:ro" -v "$pd/.env.example:/scan/.env.example:ro" "$gl_img" \
    dir /scan --no-banner --redact >"$tmp/gitleaks.log" 2>&1 || { cat "$tmp/gitleaks.log"; fail "GEN-6 : gitleaks signale un secret dans infra/ ou .env.example"; }
  if docker run --rm -v "$witness_dir:/scan:ro" "$gl_img" dir /scan --no-banner --redact >"$tmp/gitleaks-w.log" 2>&1; then
    fail "GEN-6 : gitleaks ne détecte pas le témoin"
  fi
  ok "GEN-6 : docker compose config valide ; gitleaks propre et témoin détecté"
else
  echo "  ⏭️  GEN-6 : docker compose config et gitleaks sautés (Docker absent)"
fi
ok "GEN-6 : PostgreSQL et fournisseur d'identité, versions figées, santé, royaume et base d'essai montés ; aucun secret réel, témoin détecté"

echo "═══ GEN-7 : touches des fiches de scope et globs Cursor ═══"
touches_of() {
  awk '/^---$/{n++; next} n==1' "$1" | yq -r ".$2[]?" 2>/dev/null \
    || fail "GEN-7 : frontmatter illisible dans ${1#"$tmp/"}"
}
check_scope_paths() { # <rendu> <fiche> <chemin attendu dans touches...>
  local pd="$1" fiche="$2"; shift 2
  [[ -f "$pd/$fiche" ]] || fail "GEN-7 : fiche $fiche absente"
  local t want got
  got="$(touches_of "$pd/$fiche" touches | sort | tr '\n' ' ')" || exit 1
  want="$(printf '%s\n' "$@" | sort | tr '\n' ' ')"
  [[ "$got" == "$want" ]] || fail "GEN-7 : $fiche touches « $got », attendus « $want »"
  for t in $got; do
    ( cd "$pd" && shopt -s nullglob && m=( $t ) && [[ ${#m[@]} -gt 0 ]] ) || fail "GEN-7 : $fiche touche $t, aucun chemin réel"
  done
}
cursor_globs() { awk '/^---$/{n++; next} n==1' "$1" | yq -r '.globs[]'; }
for pair in go:react python:expo dotnet:flutter; do
  b="${pair%%:*}"; f="${pair#*:}"; pd="$tmp/m-$b-$f"
  app_dir=apps/mobile; [[ "$f" == react ]] && app_dir=apps/web
  check_scope_paths "$pd" .docs/features/back/starter-back.md 'apps/api/**'
  check_scope_paths "$pd" .docs/features/front/starter-front.md "$app_dir/**" 'packages/api-client/**'
  check_scope_paths "$pd" .docs/features/core/starter-platform.md Makefile starter.mk .env.example .gitignore 'infra/**' docs/starter.md docs/security-baseline.md \
    .github/workflows/app-ci.yml .github/dependabot.yml
  # Les règles de domaine viennent du module « regles », absent de la matrice (noyau seul).
  render "g7-regles-$b" modules='["regles"]' back_tech="$b" front_tech="$f" starter_code=true
  grep -q "\`apps/api/\`" "$tmp/g7-regles-$b/.ai/rules/back.md" || fail "GEN-7 : back.md ne cite pas apps/api/"
  grep -q "\`$app_dir/\`" "$tmp/g7-regles-$b/.ai/rules/front.md" || fail "GEN-7 : front.md ne cite pas $app_dir/"
  ( cd "$pd" && bash .ai/scripts/check-features.sh --no-write >"$tmp/cf-$b-$f.log" 2>&1 ) \
    || { tail -20 "$tmp/cf-$b-$f.log"; fail "GEN-7 : check-features rouge sur le rendu $b × $f"; }
  for id in back/starter-back front/starter-front core/starter-platform; do
    ( cd "$pd" && bash .ai/scripts/check-feature-docs.sh --strict "$id" >"$tmp/cfd.log" 2>&1 ) \
      || { tail -20 "$tmp/cfd.log"; fail "GEN-7 : fiche $id incomplète (check-feature-docs --strict) sur $b × $f"; }
  done
  while IFS= read -r file; do
    ( cd "$pd" && bash .ai/scripts/features-for-path.sh "$file" ) | gq 'starter-' \
      || fail "GEN-7 : $file ($b × $f) n'est couvert par aucune fiche du code de départ"
  done < <(actual_starter_files "$pd" | grep -v '^\.docs/')
  ( cd "$pd" && bash .ai/scripts/check-feature-coverage.sh --strict >"$tmp/cov.log" 2>&1 ) \
    || { tail -20 "$tmp/cov.log"; fail "GEN-7 : couverture stricte rouge sur $b × $f"; }
done
# Front seul : la fiche front porte aussi le contrat ; tout chemin est couvert.
pd="$tmp/m-none-react"
check_scope_paths "$pd" .docs/features/front/starter-front.md 'apps/web/**' 'packages/api-client/**' apps/api/openapi.yaml
[[ ! -e "$pd/.docs/features/back/starter-back.md" ]] || fail "GEN-7 : fiche back rendue sans back"
while IFS= read -r file; do
  ( cd "$pd" && bash .ai/scripts/features-for-path.sh "$file" ) | gq 'starter-' \
    || fail "GEN-7 : $file (front seul) n'est couvert par aucune fiche du code de départ"
done < <(actual_starter_files "$pd" | grep -v '^\.docs/')
( cd "$pd" && bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 ) || fail "GEN-7 : check-features rouge en front seul"
# Règles Cursor (agent cursor) : globs = chemins de l'arborescence.
render g7-cursor agents='["cursor"]' back_tech=go front_tech=react starter_code=true
render g7-cursor-mobile agents='["cursor"]' back_tech=none front_tech=expo starter_code=true
cursor_globs "$tmp/g7-cursor/.cursor/rules/back.mdc" | gq -x 'apps/api/\*\*' || fail "GEN-7 : back.mdc ne cible pas apps/api/**"
cursor_globs "$tmp/g7-cursor/.cursor/rules/front.mdc" | gq -x 'apps/web/\*\*' || fail "GEN-7 : front.mdc ne cible pas apps/web/**"
cursor_globs "$tmp/g7-cursor/.cursor/rules/front.mdc" | gq -x 'packages/api-client/\*\*' || fail "GEN-7 : front.mdc ne cible pas packages/api-client/**"
cursor_globs "$tmp/g7-cursor-mobile/.cursor/rules/front.mdc" | gq -x 'apps/mobile/\*\*' || fail "GEN-7 : front.mdc ne cible pas apps/mobile/**"
render g7-cursor-flutter agents='["cursor"]' back_tech=go front_tech=flutter starter_code=true
for n in g7-cursor-mobile g7-cursor-flutter; do
  [[ "$(cursor_globs "$tmp/$n/.cursor/rules/front.mdc" | grep -cx 'apps/mobile/\*\*')" -eq 1 ]] || fail "GEN-7 : $n, glob apps/mobile/** absent ou dupliqué"
done
for g in $(cursor_globs "$tmp/g7-cursor/.cursor/rules/back.mdc" | grep '^apps/'; cursor_globs "$tmp/g7-cursor/.cursor/rules/front.mdc" | grep -E '^(apps|packages)/'); do
  ( cd "$tmp/g7-cursor" && shopt -s nullglob && m=( ${g%/\*\*} ) && [[ ${#m[@]} -gt 0 ]] ) || fail "GEN-7 : glob Cursor $g sans chemin réel"
done
render g7-cursor-off agents='["cursor"]' back_tech=go front_tech=react
cursor_globs "$tmp/g7-cursor-off/.cursor/rules/back.mdc" | gq '^apps/' && fail "GEN-7 : back.mdc cible apps/ sans code de départ"
# Profil minimal avec une techno forcée : la fiche back retombe dans le scope core.
render g7-minimal scope_profile=minimal back_tech=go starter_code=true
check_scope_paths "$tmp/g7-minimal" .docs/features/core/starter-back.md 'apps/api/**'
grep -q '^scope: core$' "$tmp/g7-minimal/.docs/features/core/starter-back.md" || fail "GEN-7 : fiche back hors de son dossier de scope"
( cd "$tmp/g7-minimal" && bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 ) || fail "GEN-7 : check-features rouge en profil minimal"
ok "GEN-7 : touches des fiches back, front, plateforme = arborescence ; globs Cursor ciblés ; check-features, fiches strictes et couverture stricte verts"

echo "═══ GEN-8 : CI du projet généré ═══"
ci_proj="$tmp/m-go-expo"
ci="$ci_proj/.github/workflows/app-ci.yml"
names="$(yq -r '.jobs.app.steps[] | select(.run) | .id' "$ci" | tr '\n' ' ')"
[[ "$names" == "perf-baseline lint test build audit contract-drift conformance secrets " ]] || fail "GEN-8 : étapes « $names »"
grep -q 'make -f starter.mk conformance' <(yq -r '.jobs.app.steps[] | select(.id == "conformance") | .run' "$ci") || fail "GEN-8 : conformité sans make conformance"
grep -q 'make -f starter.mk lint' <(yq -r '.jobs.app.steps[] | select(.id == "lint") | .run' "$ci") || fail "GEN-8 : contrôle sans make lint"
grep -q 'make -f starter.mk test' <(yq -r '.jobs.app.steps[] | select(.id == "test") | .run' "$ci") || fail "GEN-8 : tests sans make test"
grep -q 'make -f starter.mk build' <(yq -r '.jobs.app.steps[] | select(.id == "build") | .run' "$ci") || fail "GEN-8 : construction sans make build"
grep -q 'make -f starter.mk audit' <(yq -r '.jobs.app.steps[] | select(.id == "audit") | .run' "$ci") || fail "GEN-8 : audit sans make audit"
grep -q 'make -f starter.mk gen-client' <(yq -r '.jobs.app.steps[] | select(.id == "contract-drift") | .run' "$ci") || fail "GEN-8 : dérive sans make gen-client"
grep -q 'gitleaks' <(yq -r '.jobs.app.steps[] | select(.id == "secrets") | .run' "$ci") || fail "GEN-8 : détection de secrets sans gitleaks"
yq -r '.jobs.app.steps[] | select(.uses) | .uses' "$ci" | gq -vE '@[0-9a-f]{40}$' && fail "GEN-8 : action non figée par empreinte"
( cd "$ci_proj" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -qm init )
run_step() { # <projet> <id>
  local script; script="$(yq -r ".jobs.app.steps[] | select(.id == \"$2\") | .run" "$1/.github/workflows/app-ci.yml")"
  ( cd "$1" && bash -euo pipefail -c "$script" ) >"$tmp/step-$2.log" 2>&1
}
if [[ "$has_yaml_reader" -eq 1 ]]; then
for step in lint test build audit contract-drift conformance; do
  run_step "$ci_proj" "$step" || { cat "$tmp/step-$step.log"; fail "GEN-8 : étape $step rouge en local"; }
done
# Sans version de base (premier envoi), l'étape de référence du démarrage passe
# et le dit ; elle ne pose aucune variable.
( export BASE="" RUNNER_TEMP="$tmp" GITHUB_ENV="$tmp/github-env"; : > "$GITHUB_ENV"; run_step "$ci_proj" perf-baseline ) \
  || { cat "$tmp/step-perf-baseline.log"; fail "GEN-8 : étape perf-baseline rouge sans version de base"; }
gq -F 'No base version with a Go, .NET or Python back' "$tmp/step-perf-baseline.log" && [[ ! -s "$tmp/github-env" ]] || fail "GEN-8 : étape perf-baseline sans version de base inattendue"
printf '# drift\n' >> "$ci_proj/apps/api/openapi.yaml"
( cd "$ci_proj" && git -c user.email=t@t -c user.name=t commit -qam "contract change without client" )
run_step "$ci_proj" contract-drift && fail "GEN-8 : témoin de dérive du contrat non détecté par la CI"
( cd "$ci_proj" && git checkout -q -- . && git reset -q --hard HEAD~1 )
else
  echo "  ⏭️  GEN-8 : étapes exécutées en local sautées (make -f starter.mk lit le contrat avec un lecteur YAML : yq mikefarah v4 récent ou Docker)"
fi
if [[ "$has_docker" -eq 1 ]]; then
  run_step "$ci_proj" secrets || { cat "$tmp/step-secrets.log"; fail "GEN-8 : détection de secrets rouge sur un rendu neuf"; }
  printf 'aws_key_id = "%s%s"\n' AKIA Q7TZ3WXK5MPL2RYD > "$ci_proj/leak.txt"
  ( cd "$ci_proj" && git add leak.txt && git -c user.email=t@t -c user.name=t commit -qm leak )
  run_step "$ci_proj" secrets && fail "GEN-8 : témoin de secret non détecté par la CI"
  echo "  ✓ GEN-8 : détection de secrets verte sur le rendu, témoin détecté"
else
  echo "  ⏭️  GEN-8 : étape gitleaks non exécutée (Docker absent)"
fi
render g8-noci back_tech=go front_tech=expo starter_code=true enable_ci_guard=false
render g8-lite back_tech=go front_tech=expo starter_code=true adoption_mode=lite
render g8-tfvc back_tech=go front_tech=expo starter_code=true vcs_provider=tfvc
for n in g8-noci g8-lite g8-tfvc; do
  [[ ! -e "$tmp/$n/.github/workflows/app-ci.yml" && ! -e "$tmp/$n/.github/dependabot.yml" ]] || fail "GEN-8 : $n reçoit la CI applicative"
  same_files "$tmp/$n" $(expected_starter_files go expo no back front)
done
if [[ "$has_yaml_reader" -eq 1 ]]; then
  ok "GEN-8 : sept étapes exécutées en local (contrôle, tests, construction, audit, dérive, conformité, secrets), témoin de dérive ; absente sans CI, en lite et hors Git"
else
  ok "GEN-8 : étapes de la CI déclarées et figées ; absente sans CI, en lite et hors Git"
fi

echo "═══ GEN-9 : quality gate du projet ═══"
# QUALITY_GATE.md vient du module « procedures » ; la matrice est rendue avec le noyau seul.
gate='modules=["contrats","procedures"]'
render g9-m-go-expo "$gate" back_tech=go front_tech=expo starter_code=true & gate_pids=($!)
render g9-m-none-react "$gate" back_tech=none front_tech=react starter_code=true & gate_pids+=($!)
render g9-g2-off-go-none "$gate" back_tech=go front_tech=none & gate_pids+=($!)
render g9-g1-none "$gate" & gate_pids+=($!)
for pid in "${gate_pids[@]}"; do wait "$pid" || fail "GEN-9 : rendu avec le module procedures en échec"; done
for n in m-go-expo m-none-react; do
  [[ "$(yq -r '.quality.full_test_cmd' "$tmp/$n/.ai/config.yml")" == "make -f starter.mk check" ]] \
    || fail "GEN-9 : $n, full_test_cmd n'est pas la suite make check (make -f starter.mk check)"
  grep -q '`make check`' "$tmp/g9-$n/.ai/quality/QUALITY_GATE.md" || fail "GEN-9 : $n, QUALITY_GATE.md ne cite pas make check"
  grep -q 'make -f starter.mk check' "$tmp/g9-$n/.ai/quality/QUALITY_GATE.md" || fail "GEN-9 : $n, QUALITY_GATE.md n'explique pas la commande configurée"
  [[ "$has_yaml_reader" -eq 1 ]] || continue
  ( cd "$tmp/$n" && bash -c "$(yq -r '.quality.full_test_cmd' .ai/config.yml)" ) >"$tmp/g9-$n.log" 2>&1 \
    || { tail -20 "$tmp/g9-$n.log"; fail "GEN-9 : $n, la commande configurée est rouge sur un rendu neuf"; }
  diff <(make -s -C "$tmp/$n" check 2>&1) <(make -s -C "$tmp/$n" -f starter.mk check 2>&1) >/dev/null \
    || fail "GEN-9 : $n, make check et la commande configurée ne lancent pas la même suite"
done
for n in g2-off-go-none g1-none; do
  [[ "$(yq -r '.quality.full_test_cmd // ""' "$tmp/$n/.ai/config.yml")" == "" ]] || fail "GEN-9 : $n, full_test_cmd posé sans code de départ"
  grep -q '`make check`' "$tmp/g9-$n/.ai/quality/QUALITY_GATE.md" && fail "GEN-9 : $n, QUALITY_GATE.md cite make check sans code de départ"
done
( cd "$tmp/m-go-expo" && bash .ai/scripts/check-baseline-regression.sh --plan --base=HEAD ) | gq '^BASELINE: planned' \
  || fail "GEN-9 : la non-régression du projet ne lit pas make check"
( cd "$tmp/g2-off-go-none" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -qm init \
  && bash .ai/scripts/check-baseline-regression.sh --plan --base=HEAD 2>/dev/null ) | gq 'quality.full_test_cmd-absent' \
  || fail "GEN-9 : sans code de départ, la commande de suite complète ne doit pas être posée"
if [[ "$has_yaml_reader" -eq 1 ]]; then
  ok "GEN-9 : quality gate qui cite make check, full_test_cmd = même suite par starter.mk (verte sur rendu neuf), lue par la non-régression ; absents sans code de départ"
else
  ok "GEN-9 : quality gate qui cite make check, full_test_cmd = make -f starter.mk check, lue par la non-régression ; absents sans code de départ"
  echo "  ⏭️  GEN-9 : exécution de la commande configurée sur rendu neuf sautée (aucun lecteur YAML : yq mikefarah v4 récent ou Docker)"
fi

echo "═══ GEN-3 : génération unique (mises à jour) ═══"
# v999.0.1 modifie trois fichiers du code de départ, v999.0.2 en modifie encore un.
printf '# template change v999.0.1\n' >> "$tpl/template/apps/api/openapi.yaml"
printf '# template change v999.0.1\n' >> "$tpl/template/infra/postgres/init/01-databases.sql"
printf '# template change v999.0.1\n' >> "$tpl/template/.env.example"
printf '# template change v999.0.1\n' >> "$tpl/template/infra/compose.yaml"
gitc commit -qam "candidate + starter change" >/dev/null
gitc tag v999.0.1
printf '# template change v999.0.2\n' >> "$tpl/template/apps/api/openapi.yaml"
gitc commit -qam "candidate + starter change 2" >/dev/null
gitc tag v999.0.2

gcommit() { ( cd "$1" && git add -A && git -c user.email=t@t -c user.name=t commit -qm "$2" >/dev/null 2>&1 || true ); }
update() { # <projet> <ref> [--data k=v...]
  local p="$1" ref="$2"; shift 2
  ( cd "$p" && copier update --defaults --trust --vcs-ref="$ref" --conflict=rej "$@" ) >"$p.$ref.log" 2>&1 || {
    # Copier 9.x + py3.14 peut échouer dans son nettoyage APRÈS une mise à jour réussie.
    if ! { grep -q "Updating to template version" "$p.$ref.log" && grep -qE "_cleanup|Directory not empty" "$p.$ref.log"; }; then
      tail -n 40 "$p.$ref.log"; fail "$(basename "$p") : copier update vers $ref échoué"
    fi
  }
  grep -qE "^_commit: $ref\$" "$p/.copier-answers.yml" || fail "$(basename "$p") : _commit n'a pas atteint $ref"
  [[ -z "$(find "$p" -name '*.rej' -not -path '*/.git/*')" ]] || fail "$(basename "$p") : .rej après la mise à jour vers $ref"
}
scaffold() { # <nom> <ref> [--data k=v...]
  local name="$1" ref="$2"; shift 2
  copier copy --defaults --trust --vcs-ref="$ref" --data project_name="$name" "$@" "$tpl" "$tmp/$name" \
    >"$tmp/$name.copy.log" 2>&1 || { tail -n 30 "$tmp/$name.copy.log"; fail "$name : rendu $ref échoué"; }
  ( cd "$tmp/$name" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -qm "scaffold $ref" >/dev/null )
}

last_tag="$(git -C "$repo_root" tag --list 'v[0-9]*' --sort=-v:refname | sed -n 1p)"
[[ -n "$last_tag" ]] || fail "aucune étiquette publiée (git fetch --tags)"
gen3_kept() {
# Scénarios 1 et 2 : code modifié puis update (intact, aucun .rej) ; fichier
# d'exemple supprimé puis update (non recréé) ; fichier intact non réécrit.
s12="$tmp/s12"
scaffold s12 v999.0.0 --data back_tech=go --data front_tech=expo --data starter_code=true
printf 'x-local: owned by the project\n' >> "$s12/apps/api/openapi.yaml"
printf 'LOCAL_ONLY=1\n' >> "$s12/.env.example"
printf '\n# project change\n' >> "$s12/Makefile"
rm "$s12/infra/postgres/init/01-databases.sql"
cp "$s12/apps/api/openapi.yaml" "$tmp/s12.openapi"; cp "$s12/.env.example" "$tmp/s12.env"; cp "$s12/Makefile" "$tmp/s12.Makefile"
cp "$s12/infra/compose.yaml" "$tmp/s12.compose"
gcommit "$s12" "project changes"
for ref in v999.0.1 v999.0.2; do
  update "$s12" "$ref"
  cmp -s "$s12/apps/api/openapi.yaml" "$tmp/s12.openapi" || fail "s12 : apps/api/openapi.yaml modifié par le projet réécrit ($ref)"
  cmp -s "$s12/.env.example" "$tmp/s12.env" || fail "s12 : .env.example modifié par le projet réécrit ($ref)"
  cmp -s "$s12/Makefile" "$tmp/s12.Makefile" || fail "s12 : Makefile modifié par le projet réécrit ($ref)"
  cmp -s "$s12/infra/compose.yaml" "$tmp/s12.compose" || fail "s12 : fichier intact réécrit ($ref)"
  [[ ! -e "$s12/infra/postgres/init/01-databases.sql" ]] || fail "s12 : fichier d'exemple supprimé recréé ($ref)"
  [[ "$(answer "$s12" starter_code)" == true ]] || fail "s12 : réponse starter_code perdue ($ref)"
  grep -qx 'starter_code_generated: true' "$s12/.copier-answers.yml" || fail "s12 : marqueur perdu ($ref)"
  [[ "$(yq -r '.quality.full_test_cmd' "$s12/.ai/config.yml")" == "make -f starter.mk check" ]] || fail "s12 : full_test_cmd perdu ($ref)"
  gcommit "$s12" "update $ref"
done
ok "GEN-3 scénarios 1-2 : modifié intact, supprimé non recréé, intact non réécrit, deux passes, aucun .rej"

# Désactiver starter_code après génération ne retire pas le code du projet.
update "$s12" v999.0.2 --data starter_code=false
[[ -f "$s12/apps/api/Makefile" && -f "$s12/infra/compose.yaml" ]] || fail "s12 : désactiver starter_code a retiré le code"
ok "GEN-3 : désactiver starter_code ensuite ne retire rien"

  return 0
}
# Scénario 3 : projet sans code (dernière étiquette publiée) puis starter_code
# activé à l'update : code créé ; deuxième passe : le code modifié reste intact.
gen3_enabled() {
s3="$tmp/s3"
scaffold s3 "$last_tag"
update "$s3" v999.0.0 --data back_tech=go --data front_tech=react --data starter_code=true
same_files "$s3" $(expected_starter_files go react yes back front)
grep -qx 'starter_code_generated: true' "$s3/.copier-answers.yml" || fail "s3 : marqueur absent après activation"
gcommit "$s3" "starter enabled"
printf 'x-local: owned\n' >> "$s3/apps/api/openapi.yaml"; cp "$s3/apps/api/openapi.yaml" "$tmp/s3.openapi"
gcommit "$s3" "project change"
update "$s3" v999.0.1
cmp -s "$s3/apps/api/openapi.yaml" "$tmp/s3.openapi" || fail "s3 : code modifié réécrit à la seconde passe"
[[ "$(answer "$s3" back_tech)" == go && "$(answer "$s3" front_tech)" == react && "$(answer "$s3" starter_code)" == true ]] \
  || fail "s3 : réponses non conservées"
ok "GEN-3 scénario 3 : $last_tag sans code puis starter_code activé à l'update : code créé ; seconde passe intacte"

  return 0
}
# Activation sur un projet qui a déjà son Makefile et son .gitignore : conservés.
gen3_own_makefile() {
s3b="$tmp/s3b"
scaffold s3b "$last_tag"
printf 'all:\n\t@echo project makefile\n' > "$s3b/Makefile"; printf 'node_modules/\n' > "$s3b/.gitignore"
cp "$s3b/Makefile" "$tmp/s3b.Makefile"; cp "$s3b/.gitignore" "$tmp/s3b.gitignore"
gcommit "$s3b" "own files"
update "$s3b" v999.0.0 --data back_tech=go --data front_tech=none --data starter_code=true
cmp -s "$s3b/Makefile" "$tmp/s3b.Makefile" || fail "s3b : Makefile du projet écrasé à l'activation"
cmp -s "$s3b/.gitignore" "$tmp/s3b.gitignore" || fail "s3b : .gitignore du projet écrasé à l'activation"
[[ -f "$s3b/apps/api/Makefile" && -f "$s3b/infra/compose.yaml" && -f "$s3b/starter.mk" ]] || fail "s3b : code de départ non créé"
grep -q 'include starter.mk' "$s3b.v999.0.0.log" || fail "s3b : la mise à jour ne signale pas l'intégration à faire"
if [[ "$has_yaml_reader" -eq 1 ]]; then
# La commande configurée s'éprouve sur le bouchon du back livré (mécanique du moteur).
if ! grep -q 'no \$@ step yet' "$s3b/apps/api/Makefile"; then stub_back "$s3b"; fi
stub_front "$s3b"
# Suite complète réellement configurée, sans aucune modification manuelle : elle
# appelle starter.mk et refuse d'abord un .env versionnable (blocage explicite).
configured="$(yq -r '.quality.full_test_cmd' "$s3b/.ai/config.yml")"
[[ "$configured" == "make -f starter.mk check" ]] || fail "s3b : commande de suite complète configurée inattendue ($configured)"
rc=0; ( cd "$s3b" && bash -c "$configured" ) >"$tmp/s3b-check1.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 ]] && grep -q 'env-guard: .env is not ignored by git' "$tmp/s3b-check1.log" \
  || { cat "$tmp/s3b-check1.log"; fail "s3b : la commande configurée ne refuse pas un .env versionnable"; }
grep -q 'apps/api (go)' "$tmp/s3b-check1.log" && fail "s3b : la commande configurée a continué après le refus du garde"
printf '.env\n.env.*\n!.env.example\n' >> "$s3b/.gitignore"
( cd "$s3b" && git check-ignore -q .env && ! git check-ignore -q .env.example && grep -qx 'node_modules/' .gitignore ) \
  || fail "s3b : .env non ignoré, .env.example ignoré ou règle antérieure perdue"
( cd "$s3b" && bash -c "$configured" ) >"$tmp/s3b-check1b.log" 2>&1 || { tail -20 "$tmp/s3b-check1b.log"; fail "s3b : commande configurée rouge une fois .env ignoré"; }
grep -q 'apps/api (go)' "$tmp/s3b-check1b.log" || fail "s3b : la commande configurée n'atteint pas l'application générée"
( cd "$s3b" && bash .ai/scripts/check-baseline-regression.sh --plan --base=HEAD 2>/dev/null ) | gq '^BASELINE: planned' \
  || fail "s3b : la non-régression ne lit pas la commande configurée"
cp "$s3b/apps/api/Makefile" "$tmp/s3b.api.Makefile"
printf 'lint:\n\t@exit 5\n' > "$s3b/apps/api/Makefile"
( cd "$s3b" && bash -c "$configured" ) >/dev/null 2>&1 && fail "s3b : commande configurée verte malgré une application défaillante"
cp "$tmp/s3b.api.Makefile" "$s3b/apps/api/Makefile"
# Intégration prescrite : une ligne au Makefile du projet.
printf '\ninclude starter.mk\n' >> "$s3b/Makefile"
[[ "$(make -s -C "$s3b" all)" == "project makefile" ]] || fail "s3b : cible du Makefile du projet perdue après intégration"
make -C "$s3b" check >"$tmp/s3b-check2.log" 2>&1 || { tail -20 "$tmp/s3b-check2.log"; fail "s3b : make check rouge après intégration"; }
grep -q 'apps/api (go)' "$tmp/s3b-check2.log" || fail "s3b : make check n'atteint pas l'application générée"
printf 'lint:\n\t@exit 5\n' > "$s3b/apps/api/Makefile"
make -C "$s3b" check >/dev/null 2>&1 && fail "s3b : make check vert malgré une application défaillante"
else
  echo "  ⏭️  GEN-3 : s3b, suite configurée et make check sautés (aucun lecteur YAML : yq mikefarah v4 récent ou Docker)"
fi
  return 0
}
# Projet dont le Makefile a déjà une cible check qui réussit toujours : la suite
# configurée ne doit pas s'y fier.
gen3_own_check() {
s3c="$tmp/s3c"
scaffold s3c "$last_tag"
printf 'check lint test build audit gen-client:\n\t@echo "project $@: always green"\n' > "$s3c/Makefile"
printf '.env\n.env.*\n!.env.example\n' > "$s3c/.gitignore"
gcommit "$s3c" "own check"
update "$s3c" v999.0.0 --data back_tech=python --data front_tech=react --data starter_code=true
grep -q 'always green' "$s3c/Makefile" || fail "s3c : Makefile du projet écrasé"
if [[ "$has_yaml_reader" -eq 1 ]]; then
# Front React livré (core/starter-react-web) et back Python livré
# (core/starter-python-api) : la mécanique s'éprouve sur leurs bouchons.
stub_front "$s3c"
stub_back "$s3c"
configured="$(yq -r '.quality.full_test_cmd' "$s3c/.ai/config.yml")"
( cd "$s3c" && bash -c "$configured" ) >"$tmp/s3c.log" 2>&1 || { tail -20 "$tmp/s3c.log"; fail "s3c : suite configurée rouge"; }
grep -q 'apps/api (python)' "$tmp/s3c.log" && grep -q 'front (react)' "$tmp/s3c.log" && grep -q 'env-guard: .env ignored' "$tmp/s3c.log" \
  || fail "s3c : la suite configurée n'exécute pas les contrôles du code de départ"
grep -q 'always green' "$tmp/s3c.log" && fail "s3c : la suite configurée a lancé la cible check du projet à la place"
# La CI générée non plus ne passe pas par les cibles du Makefile conservé.
gcommit "$s3c" "starter enabled"
for step in lint test build audit contract-drift; do
  run_step "$s3c" "$step" || { cat "$tmp/step-$step.log"; fail "s3c : étape CI $step rouge"; }
  grep -q 'always green' "$tmp/step-$step.log" && fail "s3c : étape CI $step a lancé la cible du Makefile conservé"
done
grep -q 'front (react)' "$tmp/step-lint.log" || fail "s3c : l'étape CI lint n'atteint pas les applications générées"
printf 'lint:\n\t@exit 5\n' > "$s3c/apps/web/Makefile"
( cd "$s3c" && bash -c "$configured" ) >/dev/null 2>&1 && fail "s3c : suite configurée verte malgré une application défaillante"
run_step "$s3c" lint && fail "s3c : CI verte malgré une application défaillante"
else
  echo "  ⏭️  GEN-3 : s3c, suite configurée et étapes de la CI sautées (aucun lecteur YAML : yq mikefarah v4 récent ou Docker)"
fi
  return 0
}
par_run gen3-kept gen3_kept
par_run gen3-enabled gen3_enabled
par_run gen3-own-makefile gen3_own_makefile
par_run gen3-own-check gen3_own_check
par_wait || exit 1
if [[ "$has_yaml_reader" -eq 0 ]]; then
  ok "GEN-3 : activation sur un projet qui possède déjà Makefile et .gitignore : conservés, intégration signalée"
else
  ok "GEN-3 : activation sur un projet qui possède déjà Makefile et .gitignore : conservés, intégration signalée ; sans aucune modification, la suite configurée refuse un .env versionnable, puis atteint les applications et échoue sur une défaillante ; un check propre au projet ne la remplace pas, ni ses lint/test/build/audit/gen-client dans la CI ; include starter.mk rend make check disponible"
fi

echo "═══ Compatibilité : mise à jour depuis $last_tag sans starter_code ═══"
compat_entry() { # <nom> <scope_profile> <tech_profile>
  local name="$1" scope="$2" tech="$3" before ref line sc
  scaffold "$name" "$last_tag" --data scope_profile="$scope" --data tech_profile="$tech"
  before="$(cd "$tmp/$name" && grep -vE '^_commit:' .copier-answers.yml)"
  for ref in v999.0.0 v999.0.1; do
    update "$tmp/$name" "$ref"
    no_starter "$tmp/$name"
    gcommit "$tmp/$name" "update $ref"
  done
  while IFS= read -r line; do
    grep -qxF -- "$line" "$tmp/$name/.copier-answers.yml" || fail "$name : réponse perdue « $line »"
  done < <(grep -vE '^(_commit|_src_path|#)|^tech_profile: generic$' <<<"$before")
  sc="$(answer "$tmp/$name" starter_code)"
  [[ -z "$sc" || "$sc" == false ]] || fail "$name : starter_code = '$sc' sans demande"
  return 0
}
for spec in "c-generic|fullstack|generic" "c-legacy|fullstack|fullstack-dotnet-react" "c-minimal|minimal|generic"; do
  IFS='|' read -r name scope tech <<<"$spec"
  par_run "$name" compat_entry "$name" "$scope" "$tech"
done
par_wait || exit 1
ok "compatibilité : trois projets $last_tag, deux mises à jour, aucun code, aucun .rej, réponses conservées"

echo "═══ Démarrage réel des services (AIC_STARTER_LIVE) ═══"
if [[ "${AIC_STARTER_LIVE:-0}" == 1 && "$has_docker" -eq 1 ]]; then
  free_port() { python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])' 2>/dev/null; }
  # Deux projets générés sur le même poste, démarrés par leurs propres cibles.
  # Même nom de dossier sous deux parents : les services ne doivent rien partager.
  la="$tmp/live-a/aic-live-$$"; lb="$tmp/live-b/aic-live-$$"
  mkdir -p "$tmp/live-a" "$tmp/live-b"
  cp -R "$tmp/m-go-none" "$la"; cp -R "$tmp/m-none-react" "$lb"
  live_projects=("$la" "$lb")
  for lp in "$la" "$lb"; do
    pg="$(free_port)"; idp="$(free_port)"
    [[ -n "$pg" && -n "$idp" ]] || fail "live : aucun port libre"
    sed -e "s/^POSTGRES_PORT=.*/POSTGRES_PORT=$pg/" -e "s/^IDP_PORT=.*/IDP_PORT=$idp/" "$lp/.env.example" > "$lp/.env"
  done
  t0=$(date +%s)
  make -C "$la" infra-up >"$tmp/live-a.log" 2>&1 || { tail -40 "$tmp/live-a.log"; fail "live : services du projet A non prêts"; }
  t_up=$(( $(date +%s) - t0 ))
  make -C "$lb" infra-up >"$tmp/live-b.log" 2>&1 || { tail -40 "$tmp/live-b.log"; fail "live : services du projet B non prêts"; }
  na="$(make -s -C "$la" compose-project)"; nb="$(make -s -C "$lb" compose-project)"
  [[ "$na" != "$nb" ]] || fail "live : deux dossiers homonymes partagent le même projet Compose"
  [[ -n "$(docker ps -q --filter "label=com.docker.compose.project=$na")" && -n "$(docker ps -q --filter "label=com.docker.compose.project=$nb")" ]] \
    || fail "live : conteneurs des deux projets non distincts"
  docker volume inspect "${na}_postgres-data" "${nb}_postgres-data" >/dev/null 2>&1 || fail "live : volumes PostgreSQL non distincts"
  idp_a="$(grep -E '^IDP_PORT=' "$la/.env" | cut -d= -f2)"
  docker compose -p "$na" -f "$la/infra/compose.yaml" exec -T postgres \
    psql -U app -d app -tAc "select datname from pg_database where datname = 'app_test'" | gq -x app_test \
    || fail "live : base app_test absente"
  curl -fsS "http://127.0.0.1:$idp_a/realms/app/.well-known/openid-configuration" | jq -e '.issuer | endswith("/realms/app")' >/dev/null \
    || fail "live : royaume app non servi"
  admin_pw="$(grep -E '^IDP_ADMIN_PASSWORD=' "$la/.env" | cut -d= -f2-)"
  tok="$(curl -fsS -d grant_type=password -d client_id=admin-cli -d username=admin --data-urlencode "password=$admin_pw" \
    "http://127.0.0.1:$idp_a/realms/master/protocol/openid-connect/token" | jq -r .access_token)"
  n_users="$(curl -fsS -H "Authorization: Bearer $tok" "http://127.0.0.1:$idp_a/admin/realms/app/users" | jq length)"
  [[ "$n_users" -ge 2 ]] || fail "live : utilisateurs d'essai non chargés ($n_users)"
  make -C "$la" infra-down >/dev/null 2>&1 || fail "live : infra-down du projet A en échec"
  [[ -z "$(docker ps -q --filter "label=com.docker.compose.project=$na")" ]] || fail "live : infra-down n'arrête pas le projet A"
  [[ -n "$(docker ps -q --filter "label=com.docker.compose.project=$nb")" ]] || fail "live : arrêter le projet A a arrêté le projet B"
  ok "live : projet A prêt en ${t_up}s (base de test, $n_users utilisateurs d'essai) ; projets A et B isolés (conteneurs, volumes), arrêter A laisse B tourner"
else
  echo "  ⏭️  démarrage réel sauté (AIC_STARTER_LIVE=1 et Docker requis)"
fi

echo "✅ test-starter-engine"
