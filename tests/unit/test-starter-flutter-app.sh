#!/bin/bash
# test-starter-flutter-app.sh — core/starter-flutter-app (lot 10 du cahier « socles
# techniques ») : le socle front Flutter rendu par `copier copy`
# (front_tech=flutter, starter_code=true), exigence par exigence.
#
# Volet hors ligne (copier, jq, yq, git ; dart pour le retrait tout ou rien) :
#   pile et versions figées, shadcn_ui imposé (révision de l'opérateur), contenu
#   minimal, ARC-1, AUT-5, AUT-8, REU-1, SEC-8 (chaque preuve existe, FR et EN),
#   MOD-1, MNT-2, MNT-3, EXP-2, génération unique (D2), retrait tout ou rien.
# Volet réel (AIC_STARTER_LIVE=1, Docker, Flutter de apps/mobile/.fvmrc sur le poste) :
#   make check sur une paire Go × Flutter neuve (QLT-1), REU-2, témoins (ARC-2,
#   ARC-3, PRF-4, UX-1, SEC-5, SEC-6, QLT-2, MNT-1, MNT-2), make dev, scénario de
#   la paire contre le back Go et Keycloak (CTR-5, AUT-5, PRV-1), MOD-1 exécutée,
#   retrait de l'exemple, front seul (make gen-client, make check, retrait).
# Sans SDK Android sur le poste, make build tourne dans l'image d'outillage du
# socle (linux/amd64, émulée sur un poste arm64 : plusieurs minutes par construction).
# AIC_STARTER_REQUIRE_TOOLS=1 (CI) : un prérequis absent fait échouer le test.
# registre: modules=code-de-depart,rendu-et-regles,cadre-agents audit=live
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "✗ $1" >&2; exit 1; }
ok() { echo "  ✓ $1"; }
gq() { grep "$@" >/dev/null; }
require="${AIC_STARTER_REQUIRE_TOOLS:-0}"
live="${AIC_STARTER_LIVE:-0}"
for bin in copier make jq yq git; do
  command -v "$bin" >/dev/null 2>&1 && continue
  [[ "$require" == 1 ]] && fail "prérequis absent : $bin (AIC_STARTER_REQUIRE_TOOLS=1)"
  echo "⏭️  test-starter-flutter-app SKIP ($bin absent)"; exit 0
done
flutter_version="$(sed -n 's/.*"flutter": *"\([^"]*\)".*/\1/p' "$repo_root/template/apps/{% if front_tech == 'flutter' %}mobile{% endif %}/.fvmrc")"
if [[ "$live" == 1 ]]; then
  docker info >/dev/null 2>&1 || fail "AIC_STARTER_LIVE=1 demande Docker"
  [[ "$(flutter --version --machine 2>/dev/null | jq -r .frameworkVersion)" == "$flutter_version" ]] \
    || fail "AIC_STARTER_LIVE=1 demande Flutter $flutter_version sur le poste (make dev, make e2e)"
fi

unset DATABASE_URL TEST_DATABASE_URL COMPOSE_PROJECT_NAME POSTGRES_PORT FLUTTER_IN_DOCKER DART_IN_DOCKER
# Les commits de ce test ne lancent pas la maintenance automatique de git : elle
# recompacte les objets pendant que copier clone le dépôt (échec « failed to copy file »).
export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=maintenance.auto GIT_CONFIG_VALUE_0=false GIT_CONFIG_KEY_1=gc.auto GIT_CONFIG_VALUE_1=0
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-starter-flutter.XXXXXX")"
tmp="$(cd "$tmp" && pwd -P)"
pids=(); live_projects=()
# Arrête le serveur qui écoute sur un port, seulement s'il tourne dans le dossier du test.
stop_port() {
  local pid cwd
  for pid in $(lsof -nP -tiTCP:"$1" -sTCP:LISTEN 2>/dev/null || true); do
    cwd="$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | sed -n 1p)"
    case "$cwd" in "$tmp"/*) kill "$pid" 2>/dev/null || true ;; esac
  done
}
# Garde le code de sortie du test : une erreur le termine en échec même quand le
# nettoyage réussit (bash 3.2 donne $?=0 au piège après une erreur d'expansion).
finished=0
cleanup() {
  local rc=$? p
  [[ "$finished" == 1 || "$rc" -ne 0 ]] || rc=1
  stop_port 8000
  for p in ${pids[@]+"${pids[@]}"}; do pkill -TERM -P "$p" 2>/dev/null || true; kill "$p" 2>/dev/null || true; done
  # Seul ce que le test a démarré est arrêté : ses services Compose. Rien n'est
  # supprimé de Docker (conteneurs, réseaux, volumes et images restent tels quels).
  for p in ${live_projects[@]+"${live_projects[@]}"}; do
    docker compose -p "$(make -s -C "$p" compose-project 2>/dev/null)" --env-file "$p/.env" -f "$p/infra/compose.yaml" down >/dev/null 2>&1 || true
  done
  chmod -R u+w "$tmp" 2>/dev/null || true
  rm -rf "$tmp"
  exit "$rc"
}
trap cleanup EXIT

src="$tmp/src"; mkdir -p "$src"
cp "$repo_root/copier.yml" "$src/copier.yml"; cp -R "$repo_root/template" "$src/template"
tpl="$repo_root/template/apps/{% if front_tech == 'flutter' %}mobile{% endif %}"
render() { # <nom> <nom du projet> [clé=valeur...]
  local name="$1" title="$2"; shift 2
  local data=() kv
  for kv in "$@"; do data+=(--data "$kv"); done
  copier copy --defaults --trust --data project_name="$title" --data scope_profile=fullstack --data front_tech=flutter --data starter_code=true \
    ${data[@]+"${data[@]}"} "$src" "$tmp/$name" >"$tmp/$name.render.log" 2>&1 || { sed -n '1,30p' "$tmp/$name.render.log"; fail "$name : rendu en échec"; }
}
render pair "Pair App" back_tech=go
p="$tmp/pair"; app="$p/apps/mobile"; client="$p/packages/api-client"
[[ -f "$app/pubspec.yaml" ]] || fail "Pile : apps/mobile/pubspec.yaml absent, le socle Flutter n'est pas livré"

echo "═══ Pile (§ 7), MNT-2, EXP-2 : bibliothèques, versions figées, version d'exécution ═══"
for dep in dio flutter_appauth flutter_riverpod flutter_secure_storage go_router intl meta shadcn_ui; do
  yq -e ".dependencies.$dep" "$app/pubspec.yaml" >/dev/null || fail "Pile : $dep absente"
done
[[ "$(yq -r '.dependencies.api_client.path' "$app/pubspec.yaml")" == ../../packages/api-client ]] || fail "Pile : client généré non branché"
for dep in analyzer crypto flutter_lints mocktail; do yq -e ".dev_dependencies.$dep" "$app/pubspec.yaml" >/dev/null || fail "Pile : outil $dep absent"; done
for f in "$app/pubspec.yaml" "$client/pubspec.yaml"; do
  bad="$(yq -r '[.dependencies // {}, .dev_dependencies // {}] | .[] | to_entries[] | select((.value | tag) == "!!str" and (.value | test("^[0-9]+\\.[0-9]+\\.[0-9]+$") | not)) | .key' "$f")"
  [[ -z "$bad" ]] || fail "MNT-2 : version non exacte dans ${f#"$p"/} : $bad"
  lock="${f%pubspec.yaml}pubspec.lock"; [[ -f "$lock" ]] || fail "MNT-2 : ${lock#"$p"/} absent"
  while IFS='=' read -r name version; do
    [[ "$(yq -r ".packages.\"$name\".version" "$lock")" == "$version" ]] || fail "MNT-2 : $name $version différent du verrou ${lock#"$p"/}"
  done < <(yq -r '[.dependencies // {}, .dev_dependencies // {}] | .[] | to_entries[] | select((.value | tag) == "!!str") | .key + "=" + .value' "$f")
done
[[ "$flutter_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "EXP-2 : .fvmrc sans version exacte"
[[ "$(yq -r .environment.flutter "$app/pubspec.yaml")" == "$flutter_version" ]] || fail "EXP-2 : pubspec.yaml et .fvmrc diffèrent"
gq -F "ARG FLUTTER_VERSION=$flutter_version" "$app/Dockerfile.toolchain" || fail "EXP-2 : image d'outillage sur une autre version de Flutter"
grep -E '^FROM ' "$app/Dockerfile.toolchain" | gq -vE '@sha256:[0-9a-f]{64}$' && fail "MNT-2 : image de base non figée par empreinte"
for v in FLUTTER_SHA256 ANDROID_CMDLINE_TOOLS_SHA256; do gq -E "^ARG $v=[0-9a-f]{64}$" "$app/Dockerfile.toolchain" || fail "MNT-2 : $v absente"; done
gq -E '^OSV_IMAGE +:= ghcr.io/google/osv-scanner:v[0-9.]+@sha256:[0-9a-f]{64}$' "$app/Makefile" || fail "MNT-2 : osv-scanner non figé"
gq -E '^GENERATOR_IMAGE := openapitools/openapi-generator-cli:v[0-9.]+@sha256:[0-9a-f]{64}$' "$client/Makefile" || fail "MNT-2 : générateur non figé"
gq -E '^DART_IMAGE := dart:[0-9.]+@sha256:[0-9a-f]{64}$' "$client/Makefile" || fail "MNT-2 : image Dart non figée"
gq -E '^distributionSha256Sum=[0-9a-f]{64}$' "$app/android/gradle/wrapper/gradle-wrapper.properties" || fail "MNT-2 : Gradle non figé par empreinte"
yq -e '.updates[] | select(.package-ecosystem == "pub") | .directories | (contains(["/apps/*"]) and contains(["/packages/*"]))' "$p/.github/dependabot.yml" >/dev/null || fail "MNT-2 : Dependabot pub absent"
for profile in development preview production; do
  [[ "$(jq -r .APP_PROFILE "$app/config/$profile.json")" == "$profile" ]] || fail "EXP-2 : profil $profile absent"
  gq "create(\"$profile\")" "$app/android/app/build.gradle.kts" || fail "EXP-2 : saveur Android $profile absente"
done
for s in '## Déployer et publier sur les stores' 'TestFlight' 'key.properties' 'appbundle'; do gq -F "$s" "$app/README.md" || fail "EXP-2 : guide de publication incomplet ($s)"; done
ok "bibliothèques de la pile présentes, versions exactes égales aux verrous, images et Gradle par empreinte, Dependabot pub, Flutter $flutter_version partout, trois profils, guide des stores"

echo "═══ Révision de l'opérateur : shadcn_ui à la place de Material ═══"
gq -F 'ShadApp.router(' "$app/lib/app/app.dart" || fail "shadcn : l'application n'est pas un ShadApp.router"
bad="$(grep -rlE "package:flutter/(material|cupertino)\.dart|package:(material_ui|cupertino_ui)/" "$app/lib" || true)"
[[ -z "$bad" ]] || fail "shadcn : Material importé : $bad"
gq 'ShadButton' "$app/lib/ui/primitives/app_button.dart" && gq 'ShadInput' "$app/lib/ui/primitives/app_text_field.dart" || fail "shadcn : primitives d'une autre origine"
bad="$(grep -rlE '\b(ElevatedButton|TextButton|OutlinedButton|TextField|TextFormField|Scaffold|MaterialApp|AlertDialog|SnackBar)\(' "$app/lib" || true)"
[[ -z "$bad" ]] || fail "shadcn : widget Material employé : $bad"
gq -F 'shadcn_ui' "$p/.ai/rules/tech-flutter.md" && gq -F ', imposé.' "$p/.ai/rules/tech-flutter.md" || fail "shadcn : la règle tech-flutter ne l'impose pas"
gq -F '(`MaterialApp.router`)' "$p/.ai/rules/tech-flutter.md" && fail "shadcn : la règle prescrit encore MaterialApp.router"
gq -F "interface \`shadcn_ui\`" "$repo_root/.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md" || fail "shadcn : le cahier § 7 ne cite pas shadcn_ui"
ok "ShadApp.router, primitives fondées sur shadcn_ui, aucun import ni widget Material, règle et cahier qui l'imposent"

echo "═══ Contenu minimal (§ 7), ARC-1, ARC-4 ═══"
want="$( (cd "$tpl" && find . -type f) | sed -e 's#^\./##' -e 's#\.jinja$##' | sort)"
got="$( (cd "$app" && find . -type f) | sed 's#^\./##' | sort)"
[[ "$got" == "$want" ]] || fail "ARC-1 : apps/mobile diffère du socle : $(diff <(echo "$want") <(echo "$got") | sed -n '1,5p')"
section="$(sed -n '/^## Structure des dossiers/,/^## /p' "$p/.ai/rules/tech-flutter.md")"
dirs() { (cd "$1" && find . -mindepth 1 -maxdepth 1 -type d | sed 's#^\./##' | sort | tr '\n' ' '); }
rule_dirs() { grep -oE "\`$1[a-z0-9_]+/" <<<"$section" | sed -E "s#^\`$1##; s#/\$##" | sort -u | tr '\n' ' '; }
[[ "$(dirs "$app/lib")" == "app core features l10n ui " ]] || fail "ARC-1 : dossiers de lib/ : $(dirs "$app/lib")"
for d in app core features l10n ui; do gq -E "\`lib/$d/" <<<"$section" || fail "ARC-1 : lib/$d/ absent de la règle"; done
[[ "$(dirs "$app/lib/core")" == "$(rule_dirs 'lib/core/')" ]] || fail "ARC-1 : lib/core/ ($(dirs "$app/lib/core")) ≠ règle ($(rule_dirs 'lib/core/'))"
[[ "$(dirs "$app/lib/ui")" == "$(rule_dirs 'lib/ui/')" ]] || fail "ARC-1 : lib/ui/ ($(dirs "$app/lib/ui")) ≠ règle ($(rule_dirs 'lib/ui/'))"
[[ "$(dirs "$app/lib/app")" == "theme " ]] || fail "ARC-1 : lib/app/ : $(dirs "$app/lib/app")"
[[ "$(dirs "$app")" == "android config e2e ios lib test tool " ]] || fail "ARC-1 : dossiers de premier niveau : $(dirs "$app")"
for d in android config e2e ios test tool; do gq -E "\`$d/" <<<"$section" || fail "ARC-1 : $d/ absent de la règle"; done
for f in "$app"/lib/features/*; do
  [[ "$(dirs "$f")" == "application data domain presentation " ]] || fail "ARC-1 : $(basename "$f") : $(dirs "$f")"
done
for f in lib/main.dart lib/app/app.dart lib/app/router.dart lib/app/shell.dart lib/app/composition.dart lib/app/theme/app_theme.dart \
  lib/core/api/session_adapter.dart lib/core/api/api_error.dart lib/core/auth/session.dart lib/core/auth/oidc.dart lib/core/auth/authorization_agent.dart \
  lib/core/storage/secure_store.dart lib/core/config/app_config.dart lib/core/logging/logger.dart lib/l10n/app_en.arb lib/l10n/app_fr.arb \
  lib/features/account/presentation/sign_in_screen.dart lib/features/account/presentation/profile_screen.dart \
  lib/features/notes/presentation/notes_screen.dart lib/features/notes/presentation/note_editor_screen.dart lib/features/notes/presentation/note_form.dart \
  lib/features/notes/domain/note.dart lib/features/notes/data/notes_repository.dart lib/features/notes/application/notes_providers.dart \
  test/features/notes/domain/note_test.dart test/features/notes/data/notes_repository_test.dart test/features/notes/application/notes_providers_test.dart \
  test/features/notes/presentation/notes_screen_test.dart test/features/notes/presentation/note_editor_screen_test.dart test/architecture_test.dart \
  e2e/pair_test.dart analysis_options.yaml l10n.yaml pubspec.lock; do
  [[ -f "$app/$f" ]] || fail "Contenu minimal : $f absent"
done
[[ -f "$client/lib/api_client.dart" && -f "$client/lib/src/api/notes_api.dart" && -f "$client/lib/src/model/note.g.dart" ]] || fail "Contenu minimal : client Dart généré absent"
[[ ! -e "$client/package.json" && ! -e "$client/src" ]] || fail "Contenu minimal : client TypeScript rendu avec Flutter"
ok "rendu identique au socle, dossiers de lib/, lib/core/, lib/ui/ et de premier niveau égaux à la règle, module notes complet et testé, client Dart"

echo "═══ AUT-5, AUT-8 : fournisseur par configuration, retour par le schéma de l'application ═══"
gq -rnE "https?://|realms/" "$app/lib" && fail "AUT-8 : adresse d'un fournisseur ou du back écrite dans lib/"
scheme="$(jq -r .REDIRECT_SCHEME "$app/config/production.json")"
[[ "$scheme" == com.example.pairapp ]] || fail "AUT-5 : schéma inattendu ($scheme)"
gq -F "\"$scheme://auth/callback\"" "$p/infra/idp/realm-app.json" || fail "AUT-5 : retour Flutter non déclaré au royaume"
gq -F "\"$scheme\"" "$app/android/app/build.gradle.kts" && gq -F "<string>$scheme</string>" "$app/ios/Runner/Info.plist" || fail "AUT-5 : schéma absent des projets natifs"
render odd "3 l'été & <co>" back_tech=none
odd_scheme="$(jq -r .REDIRECT_SCHEME "$tmp/odd/apps/mobile/config/development.json")"
[[ "$odd_scheme" =~ ^com\.example\.[a-z][a-z0-9]*$ ]] || fail "AUT-5 : schéma invalide pour un nom de projet libre ($odd_scheme)"
if command -v xmllint >/dev/null 2>&1; then
  xmllint --noout "$tmp/odd/apps/mobile/android/app/src/main/res/values/strings.xml" "$tmp/odd/apps/mobile/ios/Runner/Info.plist" \
    || fail "AUT-5 : nom de projet mal échappé dans les fichiers natifs"
fi
ok "aucun fournisseur ni adresse dans lib/, schéma com.example.<nom> accordé au royaume, à Android et à iOS, valide pour tout nom de projet"

echo "═══ REU-1 : registre des composants ═══"
for f in "$app"/lib/ui/primitives/*.dart "$app"/lib/ui/common/*.dart "$app"/lib/ui/partials/*.dart; do
  while read -r c; do
    gq -E "^- .*\b$c\b.*\`ui/" "$p/docs/design-system-registry.md" || fail "REU-1 : $c ($(basename "$f")) absent du registre"
  done < <(sed -nE 's/^(abstract final |final )?class ([A-Z][A-Za-z]+).*/\2/p' "$f")
done
ok "chaque composant de ui/ figure au registre"

echo "═══ SEC-8 : référentiel, chaque preuve existe ═══"
check_mobile_baseline() { # <projet> <mention> : affiche le nombre de lignes
  local n=0 line proofs proof file name
  while IFS= read -r line; do
    n=$((n + 1)); proofs="${line##* | }"
    # Une ligne sans preuve porte la mention ; une ligne qui en porte une
    # (preuve partielle) voit quand même chacune de ses preuves contrôlée.
    if ! gq '`' <<<"$proofs"; then gq -F "$2" <<<"$proofs" && continue; fail "SEC-8 : ligne sans preuve ni mention : $line"; fi
    while IFS= read -r proof; do
      file="${proof%%::*}"
      [[ -f "$1/$file" ]] || fail "SEC-8 : fichier introuvable : $proof"
      # Un fichier seul ne prouve rien, sauf le contrôle qui échoue de lui-même sur
      # la faute (ses témoins sont plus bas) : sinon test ou cible nommés.
      if [[ "$proof" != *::* ]]; then
        [[ "$file" == apps/mobile/tool/architecture.dart || "$file" == apps/mobile/tool/check_manifest.dart || "$file" == apps/mobile/tool/flutter_advisories.dart ]] \
          || fail "SEC-8 : preuve par simple fichier, sans test ni contrôle nommé : $proof"
        continue
      fi
      name="${proof#*::}"
      case "$file" in
        */Makefile) gq -E "^$name:" "$1/$file" || fail "SEC-8 : cible introuvable : $proof" ;;
        *) gq -F "'$name" "$1/$file" || fail "SEC-8 : test introuvable : $proof" ;;
      esac
    done < <(grep -oE '`apps/mobile/[^`]+`' <<<"$proofs" | tr -d '`')
  done < <(grep -E '^\| MASVS-' "$1/docs/security-baseline.md")
  echo "$n"
}
n_fr="$(check_mobile_baseline "$p" 'à la charge du projet')"
render en en commit_language=en back_tech=go
n_en="$(check_mobile_baseline "$tmp/en" "project's responsibility")"
[[ "$n_fr" == 24 && "$n_en" == 24 ]] || fail "SEC-8 : $n_fr lignes MASVS en français, $n_en en anglais, 24 attendues"
# Preuves partielles (Codex ronde 1, C5) : la part non prouvée est à la charge du projet.
for c in STORAGE-1 AUTH-1 NETWORK-1 PLATFORM-2; do
  row="$(grep -E "^\| MASVS-$c \|" "$p/docs/security-baseline.md")"
  gq '`apps/mobile/' <<<"$row" && gq -F 'à la charge du projet' <<<"$row" || fail "SEC-8 : MASVS-$c sans sa part à la charge du projet"
  gq -F "project's responsibility" <<<"$(grep -E "^\| MASVS-$c \|" "$tmp/en/docs/security-baseline.md")" || fail "SEC-8 : MASVS-$c (anglais) sans sa part à la charge du projet"
done
# Codex ronde 2 (C2 à C7) : les preuves partielles portent leur part à la charge du projet.
for c in STORAGE-2 PLATFORM-1 CODE-3 CODE-4 PRIVACY-1 PRIVACY-4; do
  row="$(grep -E "^\| MASVS-$c \|" "$p/docs/security-baseline.md")"
  gq '`apps/mobile/' <<<"$row" && gq -F 'à la charge du projet' <<<"$row" || fail "SEC-8 : MASVS-$c sans sa part à la charge du projet"
done
# Codex ronde 2, C8 : la version minimale iOS annoncée est celle du projet Xcode.
ios_min="$(sed -n 's/.*IPHONEOS_DEPLOYMENT_TARGET = \([0-9.]*\);.*/\1/p' "$app/ios/Runner.xcodeproj/project.pbxproj" | sort -u)"
[[ -n "$ios_min" && "$(wc -l <<<"$ios_min" | tr -d ' ')" == 1 ]] || fail "MASVS-CODE-1 : versions minimales iOS absentes ou différentes dans le projet Xcode"
for b in "$p" "$tmp/en"; do
  gq -F "iOS ${ios_min%.0}," <<<"$(grep -E '^\| MASVS-CODE-1 \|' "$b/docs/security-baseline.md")" \
    || fail "MASVS-CODE-1 : le référentiel n'annonce pas iOS ${ios_min%.0}, version du projet Xcode"
done
gq -F '| Web V' "$p/docs/security-baseline.md" && fail "SEC-8 : lignes ASVS du navigateur pour une application sans cible web"
want_masvs="$(printf 'MASVS-%s\n' STORAGE-1 STORAGE-2 CRYPTO-1 CRYPTO-2 AUTH-1 AUTH-2 AUTH-3 NETWORK-1 NETWORK-2 PLATFORM-1 PLATFORM-2 PLATFORM-3 CODE-1 CODE-2 CODE-3 CODE-4 RESILIENCE-1 RESILIENCE-2 RESILIENCE-3 RESILIENCE-4 PRIVACY-1 PRIVACY-2 PRIVACY-3 PRIVACY-4 | sort)"
[[ "$(grep -oE '^\| MASVS-[A-Z]+-[0-9]' "$p/docs/security-baseline.md" | cut -c3- | sort)" == "$want_masvs" ]] || fail "SEC-8 : contrôles MASVS manquants ou en double"
# Témoin : une preuve ramenée à un simple fichier est refusée.
cp "$p/docs/security-baseline.md" "$tmp/baseline.md"
perl -pi -e 's#`apps/mobile/test/core/auth/session_test.dart::revokes the refresh token on sign-out, then purges`#`apps/mobile/test/core/auth/session_test.dart`#' "$p/docs/security-baseline.md"
cmp -s "$tmp/baseline.md" "$p/docs/security-baseline.md" && fail "SEC-8 : témoin de preuve nue non planté"
(check_mobile_baseline "$p" 'à la charge du projet') >"$tmp/bare.log" 2>&1 && fail "SEC-8 : preuve par simple fichier acceptée"
gq -F 'preuve par simple fichier' "$tmp/bare.log" || { cat "$tmp/bare.log"; fail "SEC-8 : rouge pour une autre raison"; }
# Témoin : un titre de test qui n'existe pas est refusé.
cp "$tmp/baseline.md" "$p/docs/security-baseline.md"
perl -pi -e 's#then purges`#then purges quietly`#' "$p/docs/security-baseline.md"
(check_mobile_baseline "$p" 'à la charge du projet') >"$tmp/missing.log" 2>&1 && fail "SEC-8 : titre de test inexistant accepté"
gq -F 'test introuvable' "$tmp/missing.log" || { cat "$tmp/missing.log"; fail "SEC-8 : rouge pour une autre raison"; }
cp "$tmp/baseline.md" "$p/docs/security-baseline.md"
render front-alone front-alone
[[ "$(check_mobile_baseline "$tmp/front-alone" 'à la charge du projet')" == 24 ]] || fail "SEC-8 : front seul sans ses 24 lignes MASVS"
gq 'Chacune des 259 exigences' "$tmp/front-alone/docs/security-baseline.md" && fail "SEC-8 : un front seul annonce les 259 exigences du back"
ok "24 contrôles MASVS : preuve existante (test nommé, cible ou contrôle) ou « à la charge du projet », FR et EN, front seul ; preuve nue et titre inconnu refusés"

echo "═══ MNT-3, MOD-1 : README et procédure ═══"
for s in '## Démarrer' '## Structure' '## Ajouter une feature' '## Variables' '## Déployer' "## Retirer l'exemple"; do gq -F "$s" "$app/README.md" || fail "MNT-3 : section « $s » absente"; done
for s in '## Getting started' '## Layout' '## Adding a feature' '## Variables' '## Deploying' '## Removing the example'; do gq -F "$s" "$tmp/en/apps/mobile/README.md" || fail "D12 : section « $s » absente du README anglais"; done
[[ "$(sed -n '/^## Ajouter une feature/,/^## Variables/p' "$app/README.md" | wc -l | tr -d ' ')" -le 60 ]] || fail "MOD-1 : procédure de plus d'une page"
for v in APP_PROFILE API_BASE_URL OIDC_ISSUER OIDC_CLIENT_ID REDIRECT_SCHEME; do gq -F "\`$v\`" "$app/README.md" && jq -e "has(\"$v\")" "$app/config/production.json" >/dev/null || fail "MNT-3 : $v non documentée"; done
gq -E 'flutter pub add [a-z_]+( |$)' "$app/README.md" && fail "D13 : le guide ajoute un paquet sans version exacte"
# Révision du 02/12/2026 : parcours sur appareil et bibliothèques iOS à la charge du
# projet, avec la marche à suivre, dans le README (FR, EN) et le référentiel.
for want in '### À la charge du projet' 'Xcode avec un simulateur' 'Podfile.lock' 'Package.resolved' 'relancer l'"'"'application'; do
  gq -F "$want" "$app/README.md" || fail "révision 02/12 : « $want » absent du README"
done
for want in "### The project's responsibility" 'Xcode with an iOS simulator' 'Podfile.lock' 'Package.resolved'; do
  gq -F "$want" "$tmp/en/apps/mobile/README.md" || fail "révision 02/12 : « $want » absent du README anglais"
done
for c in AUTH-1 CODE-3; do
  gq -F 'README de `apps/mobile`, section « À la charge du projet »' <<<"$(grep -E "^\| MASVS-$c \|" "$p/docs/security-baseline.md")" || fail "révision 02/12 : MASVS-$c ne renvoie pas à la marche à suivre"
done
ok "README en six sections (FR et EN), procédure d'une page, variables de chaque profil documentées"

echo "═══ D2 : génération unique ═══"
repo="$tmp/repo"; mkdir "$repo"; cp "$repo_root/copier.yml" "$repo/"; cp -R "$repo_root/template" "$repo/template"
g() { git -C "$1" -c user.email=t@t -c user.name=t "${@:2}"; }
g "$repo" init -q; g "$repo" add -A; g "$repo" commit -qm v1; g "$repo" tag v999.0.0
copier copy --defaults --trust --data project_name=upd --data scope_profile=fullstack --data front_tech=flutter --data starter_code=true "$repo" "$tmp/upd" >/dev/null 2>&1 || fail "D2 : rendu en échec"
g "$tmp/upd" init -q; echo '// projet' >> "$tmp/upd/apps/mobile/lib/main.dart"; rm "$tmp/upd/apps/mobile/tool/bundle_size.dart"; g "$tmp/upd" add -A; g "$tmp/upd" commit -qm v1
echo '// v2' >> "$repo/template/apps/{% if front_tech == 'flutter' %}mobile{% endif %}/lib/main.dart"; g "$repo" commit -qam v2; g "$repo" tag v999.0.1
(cd "$tmp/upd" && copier update --defaults --trust >"$tmp/upd.log" 2>&1) || { tail -20 "$tmp/upd.log"; fail "D2 : copier update en échec"; }
gq '// projet' "$tmp/upd/apps/mobile/lib/main.dart" && ! gq '// v2' "$tmp/upd/apps/mobile/lib/main.dart" || fail "D2 : code réécrit par copier update"
[[ ! -e "$tmp/upd/apps/mobile/tool/bundle_size.dart" && -z "$(find "$tmp/upd" -name '*.rej')" ]] || fail "D2 : fichier recréé ou .rej"
ok "copier update : code modifié intact, fichier supprimé non recréé, aucun .rej"

echo "═══ remove-example : tout ou rien ═══"
if command -v dart >/dev/null 2>&1; then
  render atom atom; aa="$tmp/atom/apps/mobile"; rm "$aa/lib/app/shell.dart"
  (cd "$aa" && dart tool/remove_example.dart) >"$tmp/atom.log" 2>&1 && fail "remove-example : vert alors qu'un fichier à modifier manque"
  [[ -d "$aa/lib/features/notes" && -d "$aa/test/features/notes" ]] && gq 'example:begin' "$aa/lib/app/router.dart" && jq -e 'has("notesListTitle")' "$aa/lib/l10n/app_en.arb" >/dev/null \
    || fail "remove-example : un échec laisse l'exemple à moitié retiré"
  gq -F 'nothing was removed' "$tmp/atom.log" || fail "remove-example : refus sans explication"
  ok "un fichier manquant arrête le retrait avant toute modification"
  # Codex ronde 3, D2 : marqueurs mal appariés, ou référence à l'exemple hors
  # des blocs : refus avant toute modification.
  render atom2 atom2; ab="$tmp/atom2/apps/mobile"; cp "$ab/lib/app/router.dart" "$tmp/router.keep"
  for case in 's#(.*)// example:end\n#$1#s' 's#(// example:end\n)#$1  // example:end\n#' 's#(// example:end\n)#$1final leftover = NotesScreen.path;\n#'; do
    cp "$tmp/router.keep" "$ab/lib/app/router.dart"; perl -0pi -e "$case" "$ab/lib/app/router.dart"
    cmp -s "$tmp/router.keep" "$ab/lib/app/router.dart" && fail "remove-example : témoin de marqueurs non planté ($case)"
    cp "$ab/lib/app/router.dart" "$tmp/router.planted"
    (cd "$ab" && dart tool/remove_example.dart) >"$tmp/atom2.log" 2>&1 && fail "remove-example : marqueurs ou restes acceptés ($case)"
    gq -F 'nothing was removed' "$tmp/atom2.log" && cmp -s "$tmp/router.planted" "$ab/lib/app/router.dart" && [[ -d "$ab/lib/features/notes" ]] \
      && jq -e 'has("notesListTitle")' "$ab/lib/l10n/app_en.arb" >/dev/null || { cat "$tmp/atom2.log"; fail "remove-example : un refus a modifié l'application ($case)"; }
  done
  ok "marqueur absent ou en trop, référence à l'exemple hors des blocs : retrait refusé avant toute modification"
  # Codex ronde 1, A4 : par make, sur un front seul, le contrat n'est pas touché
  # quand un fichier de l'application manque.
  if [[ "$(flutter --version --machine 2>/dev/null | jq -r .frameworkVersion)" == "$flutter_version" ]]; then
    fa0="$tmp/front-alone/apps/mobile"; cp "$tmp/front-alone/apps/api/openapi.yaml" "$tmp/contract.yaml"; mv "$fa0/lib/app/shell.dart" "$tmp/shell.dart"
    make -C "$fa0" remove-example FLUTTER_IN_DOCKER=0 >"$tmp/fa0.log" 2>&1 && fail "remove-example : make vert alors qu'un fichier à modifier manque"
    cmp -s "$tmp/contract.yaml" "$tmp/front-alone/apps/api/openapi.yaml" || fail "remove-example : le contrat a changé avant la vérification"
    [[ -d "$fa0/lib/features/notes" ]] || fail "remove-example : l'application a changé malgré l'échec"
    mv "$tmp/shell.dart" "$fa0/lib/app/shell.dart"
    ok "make remove-example : la vérification précède toute modification du contrat et de l'application"
    # Codex ronde 2, B3 : un échec sur le contrat (yq) arrête le retrait, sans
    # toucher l'application ni laisser de fichier temporaire.
    fakeyq="$tmp/fakeyq"; mkdir -p "$fakeyq"
    printf '#!/bin/sh\nif [ "$1" = --version ]; then echo "yq (https://github.com/mikefarah/yq/) version v4.45.4"; exit 0; fi\nexit 42\n' > "$fakeyq/yq"
    chmod +x "$fakeyq/yq"
    PATH="$fakeyq:$PATH" make -C "$fa0" remove-example FLUTTER_IN_DOCKER=0 >"$tmp/fa1.log" 2>&1 && fail "remove-example : make vert alors que yq échoue sur le contrat"
    cmp -s "$tmp/contract.yaml" "$tmp/front-alone/apps/api/openapi.yaml" && [[ ! -e "$tmp/front-alone/apps/api/openapi.yaml.tmp" ]] \
      || fail "remove-example : contrat modifié ou fichier temporaire laissé après l'échec de yq"
    [[ -d "$fa0/lib/features/notes" ]] && gq 'example:begin' "$fa0/lib/app/router.dart" || fail "remove-example : l'application a changé malgré l'échec sur le contrat"
    gq -F 'could not be changed' "$tmp/fa1.log" || { cat "$tmp/fa1.log"; fail "remove-example : échec sur le contrat sans explication"; }
    ok "make remove-example : un échec sur le contrat arrête le retrait, l'application reste intacte"
  else
    [[ "$require" == 1 ]] && fail "prérequis absent : Flutter $flutter_version (AIC_STARTER_REQUIRE_TOOLS=1)"
    echo "  ⏭️  retrait par make sauté (Flutter $flutter_version absent)"
  fi
  # Codex ronde 1, A2 : make dev passe le profil Android à Android seulement.
  fake="$tmp/fakeflutter"; mkdir -p "$fake"
  printf '#!/bin/sh\ncase "$1" in\n  --version) echo "{\\"frameworkVersion\\":\\"%s\\"}" ;;\n  devices) cat "$FAKE_DEVICES" ;;\n  run) echo "FLUTTER-RUN $*" ;;\nesac\n' "$flutter_version" > "$fake/flutter"; chmod +x "$fake/flutter"
  devrun() { PATH="$fake:$PATH" FAKE_DEVICES="$tmp/devices.json" make -s -C "$tmpl_app" dev "$@" 2>&1; }
  render devmk devmk; tmpl_app="$tmp/devmk/apps/mobile"
  printf '[{"id":"ABC","targetPlatform":"ios"}]' > "$tmp/devices.json"
  out="$(devrun)"; gq -F 'FLUTTER-RUN run -d ABC --dart-define-from-file' <<<"$out" || { echo "$out"; fail "make dev : iOS lancé avec un profil Android"; }
  printf '[{"id":"emulator-5554","targetPlatform":"android-arm64"},{"id":"ABC","targetPlatform":"ios"}]' > "$tmp/devices.json"
  # Codex ronde 4, C1 : sur Android, les deux redirections adb sont exigées ;
  # adb absent ou en échec arrête make dev en le disant.
  printf '#!/bin/sh\necho "ADB $*" >> "$FAKE_ADB_LOG"\nexit "${FAKE_ADB_RC:-0}"\n' > "$fake/adb"; chmod +x "$fake/adb"
  rm -f "$tmp/adb.log"
  out="$(FAKE_ADB_LOG="$tmp/adb.log" devrun ADB="$fake/adb")"
  gq -F 'FLUTTER-RUN run -d emulator-5554 --flavor development' <<<"$out" || { echo "$out"; fail "make dev : Android lancé sans son profil"; }
  [[ "$(cat "$tmp/adb.log")" == "$(printf 'ADB -s emulator-5554 reverse tcp:8000 tcp:8000\nADB -s emulator-5554 reverse tcp:8080 tcp:8080')" ]] \
    || { cat "$tmp/adb.log"; fail "make dev : ports du back et du fournisseur non redirigés vers l'émulateur"; }
  out="$(devrun ADB=)" && fail "make dev : Android lancé sans adb"
  gq -F 'adb not found' <<<"$out" && ! gq -F 'FLUTTER-RUN' <<<"$out" || { echo "$out"; fail "make dev : absence d'adb non dite, ou application lancée"; }
  out="$(FAKE_ADB_LOG="$tmp/adb.log" FAKE_ADB_RC=1 devrun ADB="$fake/adb")" && fail "make dev : redirection adb en échec acceptée"
  gq -F 'adb reverse of the port 8000 failed' <<<"$out" && ! gq -F 'FLUTTER-RUN' <<<"$out" || { echo "$out"; fail "make dev : échec de redirection non dit, ou application lancée"; }
  out="$(devrun DEVICE=ABC)"; gq -F 'FLUTTER-RUN run -d ABC --dart-define-from-file' <<<"$out" || { echo "$out"; fail "make dev : appareil demandé ignoré"; }
  printf '[{"id":"macos","targetPlatform":"darwin"}]' > "$tmp/devices.json"
  gq -F 'no Android emulator, iOS simulator or device found' <<<"$(devrun)" || fail "make dev : absence d'appareil mobile non dite"
  ok "make dev : profil Android pour Android seulement, iOS sans profil, appareil choisi par DEVICE ; ports redirigés par adb, adb absent ou en échec refusé"
  # Gradle émulé bloqué sous Rosetta (volet réel, ronde 2) : chaque flutter build
  # est borné par timeout ; une passe bloquée est refaite une fois, deux blocages
  # échouent. Faux timeout (124 = délai dépassé) et faux flutter qui produit un
  # APK et un manifeste fusionné valides.
  printf '#!/bin/sh\nn=$(cat "$FAKE_COUNT" 2>/dev/null || echo 0); n=$((n + 1)); echo $n > "$FAKE_COUNT"\ncase " $FAKE_HANG " in *" $n "*) exit 124 ;; esac\nshift 3; exec "$@"\n' > "$fake/timeout"; chmod +x "$fake/timeout"
  printf '#!/bin/sh\ncase "$1" in\n  --version) echo "{\\"frameworkVersion\\":\\"%s\\"}" ;;\n  build) d=build/app/intermediates/merged_manifests/productionRelease/processProductionReleaseManifest; mkdir -p "$d" build/app/outputs/flutter-apk; cp "$FAKE_MANIFEST" "$d/AndroidManifest.xml"; (cd "$FAKE_APK_DIR" && zip -qX -r - .) > build/app/outputs/flutter-apk/app-production-release.apk ;;\nesac\n' "$flutter_version" > "$fake/flutter"
  mkdir -p "$tmp/apkdir"; echo apk > "$tmp/apkdir/classes.dex"
  # Faux Gradle (arbre résolu : module de projet, version imposée par ->) et faux
  # osv-scanner qui garde l'inventaire reçu (SEC-6, bibliothèques natives).
  printf 'productionReleaseRuntimeClasspath - Runtime classpath.\n+--- project :flutter_appauth\n|    \\--- net.openid:appauth:0.11.1\n|         \\--- androidx.browser:browser:1.4.0 -> 1.8.0 (*)\n+--- androidx.core:core:{strictly 1.13.1} -> 1.13.1 (c)\n\\--- androidx.core:core:1.12.0 -> 1.13.1\n' > "$tmp/tree.txt"
  printf '#!/bin/sh\ncat "$FAKE_TREE"\n' > "$fake/gradlew"; chmod +x "$fake/gradlew"
  printf '#!/bin/sh\nfor a in "$@"; do case "$a" in --lockfile=*) cp "${a#--lockfile=}" "$FAKE_INVENTORY" ;; esac; done\n' > "$fake/osv-scanner"; chmod +x "$fake/osv-scanner"
  printf '<manifest xmlns:android="x" package="com.example.devmk">\n<uses-permission android:name="android.permission.INTERNET" />\n<application android:allowBackup="false" android:fullBackupContent="false" android:dataExtractionRules="@xml/data_extraction_rules" android:networkSecurityConfig="@xml/network_security_config">\n<activity android:name="com.example.devmk.MainActivity" android:exported="true"><intent-filter><action android:name="android.intent.action.MAIN" /><category android:name="android.intent.category.LAUNCHER" /></intent-filter></activity>\n</application>\n</manifest>\n' > "$tmp/fake-manifest.xml"
  buildrun() { rm -f "$tmp/count" "$tmp/inventory"; PATH="$fake:$PATH" FAKE_COUNT="$tmp/count" FAKE_HANG="$1" FAKE_MANIFEST="$tmp/fake-manifest.xml" FAKE_APK_DIR="$tmp/apkdir" FAKE_TREE="$tmp/tree.txt" FAKE_INVENTORY="$tmp/inventory" make -s -C "$tmpl_app" build IN_TOOLCHAIN=1 SIZE_CHECK=0 GRADLEW="$fake/gradlew" >"$tmp/build-bound.log" 2>&1; }
  buildrun "1" || { cat "$tmp/build-bound.log"; fail "make build : une passe bloquée puis refaite n'aboutit pas"; }
  # Trois constructions (une refaite), puis Gradle, chacun borné.
  [[ "$(cat "$tmp/count")" == 4 ]] && gq -F 'stopped after 40m (pass first, try 1)' "$tmp/build-bound.log" \
    || { cat "$tmp/build-bound.log"; fail "make build : passe bloquée non refaite ou non dite"; }
  [[ "$(grep -v '^#' "$tmp/inventory" | tr '\n' ' ')" == "androidx.browser:browser:1.8.0=productionReleaseRuntimeClasspath androidx.core:core:1.13.1=productionReleaseRuntimeClasspath net.openid:appauth:0.11.1=productionReleaseRuntimeClasspath empty= " ]] \
    || { cat "$tmp/inventory"; fail "SEC-6 : inventaire natif inexact (versions résolues, sans module de projet ni contrainte)"; }
  printf 'productionReleaseRuntimeClasspath\n+--- project :flutter_appauth\n' > "$tmp/tree.txt"
  buildrun "" && fail "SEC-6 : inventaire natif vide accepté"
  gq -F 'the inventory would be empty' "$tmp/build-bound.log" || { cat "$tmp/build-bound.log"; fail "SEC-6 : inventaire vide refusé pour une autre raison"; }
  buildrun "2 3" && fail "make build : deux blocages de la même passe acceptés"
  gq -F 'stopped after 40m (pass again, try 2)' "$tmp/build-bound.log" || { cat "$tmp/build-bound.log"; fail "make build : second blocage non dit"; }
  # Codex rondes 5 et 6, C1 (SEC-6) : avis du SDK Flutter figé (paquet Pub,
  # étiquettes de flutter/flutter et dart-lang/sdk, révisions), lus dans OSV ;
  # une réponse portant un avis échoue en nommant ce qu'il touche.
  adv() { (cd "$tmpl_app" && dart tool/flutter_advisories.dart --flutter=3.50.1 --dart=3.14.0 --response="$1") >"$tmp/adv.log" 2>&1; }
  printf '{"results":[{},{},{"vulns":[{"id":"GHSA-test-dart-sdk1"}]}]}' > "$tmp/osv-flutter.json"
  adv "$tmp/osv-flutter.json" && fail "SEC-6 : avis du SDK Dart accepté"
  gq -F 'Dart 3.14.0 (github.com/dart-lang/sdk) is affected by GHSA-test-dart-sdk1' "$tmp/adv.log" || { cat "$tmp/adv.log"; fail "SEC-6 : avis du SDK refusé sans être nommé"; }
  printf '{"results":[{},{},{}]}' > "$tmp/osv-none.json"
  adv "$tmp/osv-none.json" && gq -F 'no known vulnerability in OSV for Flutter 3.50.1 (Pub package flutter), Flutter 3.50.1 (github.com/flutter/flutter), Dart 3.14.0 (github.com/dart-lang/sdk)' "$tmp/adv.log" \
    || { cat "$tmp/adv.log"; fail "SEC-6 : SDK sans avis refusé"; }
  printf 'not json' > "$tmp/osv-bad.json"
  adv "$tmp/osv-bad.json" && fail "SEC-6 : réponse illisible d'OSV acceptée"
  printf '{"results":[{}]}' > "$tmp/osv-short.json"
  adv "$tmp/osv-short.json" && fail "SEC-6 : réponse d'OSV incomplète acceptée"
  # Codex ronde 7 : une réponse mal formée échoue, elle ne vaut jamais « aucun avis ».
  for bad in '{"results":[null,null,null]}' '{"results":[{},{},{"vulns":"x"}]}' '{"results":[{},{},{"vulns":[null]}]}' '{"results":[{},{},{"vulns":[{"summary":"no id"}]}]}'; do
    printf '%s' "$bad" > "$tmp/osv-malformed.json"
    adv "$tmp/osv-malformed.json" && fail "SEC-6 : réponse d'OSV mal formée acceptée ($bad)"
    gq -F 'unreadable answer of OSV' "$tmp/adv.log" || { cat "$tmp/adv.log"; fail "SEC-6 : réponse mal formée refusée pour une autre raison ($bad)"; }
  done
  gq -F 'dart run tool/flutter_advisories.dart' "$tmpl_app/Makefile" || fail "SEC-6 : make audit ne contrôle pas les avis du SDK Flutter"
  ok "make build : flutter build borné par un délai, passe bloquée refaite une fois, deux blocages refusés ; bibliothèques natives Android inventoriées (versions résolues) et passées à osv-scanner, inventaire vide refusé ; avis OSV du SDK Flutter et de Dart nommés et refusés, réponse illisible ou incomplète refusée"
else
  [[ "$require" == 1 ]] && fail "prérequis absent : dart (AIC_STARTER_REQUIRE_TOOLS=1)"
  echo "  ⏭️  retrait tout ou rien sauté (dart absent)"
fi

if [[ "$live" != 1 ]]; then
  echo "  ⏭️  volet réel sauté (AIC_STARTER_LIVE=1, Docker, Flutter $flutter_version)"
  echo "✅ test-starter-flutter-app PASS (hors ligne)"; finished=1; exit 0
fi

# ─── Volet réel ───
for port in 8000 8080; do
  python3 -c "import socket;s=socket.socket();s.bind(('127.0.0.1',$port));s.close()" 2>/dev/null || fail "volet réel : port $port occupé"
done
free_port() { python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])'; }
isolate() { # <projet>
  local port; port="$(free_port)"
  sed -e "s/^POSTGRES_PORT=.*/POSTGRES_PORT=$port/" -e "s/localhost:5432/localhost:$port/g" "$1/.env.example" > "$1/.env"
  printf 'COMPOSE_PROJECT_NAME=%s\n' "aic-flutter-$(basename "$1")-$$" >> "$1/.env"
  g "$1" init -q; g "$1" add -A; g "$1" commit -qm init; live_projects+=("$1")
}
isolate "$p"

echo "═══ QLT-1 : make check sur une paire Go × Flutter neuve ═══"
make -C "$p" check >"$tmp/check.log" 2>&1 || { tail -60 "$tmp/check.log"; fail "QLT-1 : make check rouge sur un rendu neuf"; }
for line in 'every dependency pinned exactly' 'check-architecture: ' 'coverage: business logic' 'coverage: session' 'same content on two builds' \
  'within +20 %' 'No issues found' 'matches apps/api/openapi.yaml (snapshot and regenerated Dart client)' 'VERDICT CTR-4 pass'; do
  gq -F "$line" "$tmp/check.log" || fail "QLT-1 : « $line » absent de make check"
done
make -C "$p" gen-client >"$tmp/gen.log" 2>&1 || { tail -5 "$tmp/gen.log"; fail "REU-2 : make gen-client en échec"; }
[[ -z "$(g "$p" status --porcelain)" ]] || { g "$p" status --short; fail "REU-2 : make check ou gen-client laisse une différence"; }
ok "make check vert (lint, tests et couverture, contrat et client régénéré, construction deux fois et taille, audit, conformité du back), client régénéré sans différence"

echo "═══ Témoins : chaque contrôle détecte la faute plantée ═══"
restore() { g "$p" checkout -q -- apps/mobile packages/api-client; g "$p" clean -fdq -- apps/mobile/lib apps/mobile/test apps/mobile/tool; }
arch() { # <exigence> <motif> <fichier> <contenu>
  local rc=0
  mkdir -p "$(dirname "$app/$3")"; printf '%s\n' "$4" > "$app/$3"
  (cd "$app" && dart run tool/architecture.dart) >"$tmp/arch.log" 2>&1 || rc=$?
  restore
  [[ "$rc" -eq 1 ]] && gq -F "$2" "$tmp/arch.log" || { cat "$tmp/arch.log"; fail "$1 : témoin non détecté ($3, rc=$rc)"; }
}
witness() { # <exigence> <cible> <motif attendu> <fichier> <contenu>
  local rc=0
  mkdir -p "$(dirname "$app/$4")"; printf '%s\n' "$5" > "$app/$4"
  make -C "$app" "$2" >"$tmp/witness.log" 2>&1 || rc=$?
  restore
  [[ "$rc" -ne 0 ]] && gq -F "$3" "$tmp/witness.log" || { tail -15 "$tmp/witness.log"; fail "$1 : témoin non détecté ($4, rc=$rc)"; }
}
(cd "$app" && dart run tool/architecture.dart) >/dev/null || fail "ARC-2 : contrôle d'architecture rouge sans faute"
arch ARC-2 'a feature never imports another one' lib/features/other/data/x.dart "import 'package:app/features/notes/domain/note.dart'; const x = NoteRules.titleMax;"
arch ARC-2 'a feature never imports another one' lib/features/other/data/rel.dart "import '../../notes/domain/note.dart'; const x = NoteRules.titleMax;"
arch ARC-2 'a feature never imports another one' lib/features/other/data/exp.dart "export 'package:app/features/notes/domain/note.dart';"
arch ARC-2 'a feature never imports another one' lib/features/other/data/cond.dart "import 'package:meta/meta.dart' if (dart.library.io) 'package:app/features/notes/domain/note.dart';"
arch ARC-2 'core/ depends on core/ and l10n/ only' lib/core/api/up.dart "import 'package:app/features/notes/domain/note.dart'; const x = NoteRules.titleMax;"
arch ARC-2 'ui/ depends on ui/ and l10n/ only' lib/ui/common/bad.dart "import 'package:app/core/api/api_error.dart'; const x = ApiError.network();"
arch ARC-2 'domain/ is plain Dart' lib/features/notes/domain/bad.dart "import 'package:flutter/widgets.dart'; const x = SizedBox();"
arch ARC-2 'screens use application/, never data/' lib/features/notes/presentation/bad.dart "import 'package:app/features/notes/data/notes_repository.dart'; const x = NotesRepository.pageSize;"
arch ARC-2 'the generated client stays in data/' lib/features/notes/application/bad.dart "import 'package:api_client/api_client.dart'; typedef X = NotesApi;"
arch ARC-2 'dio is used in lib/core only' lib/features/notes/data/net.dart "import 'package:dio/dio.dart'; typedef X = Dio;"
arch ARC-2 'network access stays in lib/core: no dart:io outside' lib/features/notes/presentation/net.dart "import 'dart:io'; Object n() => HttpClient();"
arch ARC-2 'network access stays in lib/core: no package:http outside' lib/ui/common/web.dart "import 'package:http/http.dart' as http; Object n() => http.get;"
arch ARC-2 'flutter_secure_storage is used in lib/core/storage only' lib/core/auth/leak.dart "import 'package:flutter_secure_storage/flutter_secure_storage.dart'; typedef X = FlutterSecureStorage;"
arch ARC-3 'mutable global state is forbidden' lib/core/api/state.dart "var counter = 0;"
arch ARC-3 'mutable global state is forbidden' lib/core/api/cache.dart "final cache = <String>[];"
arch ARC-3 'mutable global state is forbidden' lib/core/api/stat.dart "abstract final class S { static String value = ''; }"
arch ARC-3 'single entry point: Dio is built in lib/app/composition.dart only' lib/core/api/second.dart "import 'package:dio/dio.dart'; typedef Client = Dio; Object make() => Client();"
arch ARC-3 'single entry point: Session is built' lib/features/notes/data/s.dart "import 'package:app/core/auth/session.dart' as s; Object make(dynamic c) => s.Session(config: c, agent: c, store: c, oidc: c);"
arch ARC-3 'is created in lib/main.dart only' lib/app/scope.dart "import 'package:flutter_riverpod/flutter_riverpod.dart'; Object c() => ProviderContainer();"
arch PRF-4 'ListView.builder, never ListView(children' lib/ui/common/l.dart "import 'package:flutter/widgets.dart'; Widget l() => ListView(children: const []);"
arch PRF-4 'never built at once in a Column' lib/ui/common/c.dart "import 'package:flutter/widgets.dart'; Widget c(List<String> a) => Column(children: [for (final s in a) Text(s)]);"
arch PRF-4 'images are sized' lib/ui/common/i.dart "import 'package:flutter/widgets.dart'; Widget i() => Image.network('https://example.com/a.png');"
arch UX-1 'use a translation key' lib/ui/common/t.dart "import 'package:flutter/widgets.dart'; Widget t() => const Text('Hello');"
arch UX-1 'use a translation key' lib/features/notes/presentation/b.dart "import 'package:app/ui/primitives/app_button.dart'; Object b() => const AppButton(label: 'Save', onPressed: null);"
arch UX-1 'use a token of the theme' lib/ui/common/k.dart "import 'package:flutter/widgets.dart'; const k = Color(0xffff0000);"
arch UX-1 'use a token of the theme' lib/ui/common/m.dart "import 'package:flutter/material.dart' as m; Object k() => m.Colors.red;"
arch SEC-8 'shadcn_ui replaces Material' lib/ui/common/mat.dart "import 'package:flutter/material.dart'; typedef X = ElevatedButton;"
arch SEC-8 'print and debugPrint are forbidden' lib/core/logging/p.dart "void p() => print('x');"
arch SEC-8 'no badCertificateCallback' lib/core/api/tls.dart "import 'dart:io'; void t(HttpClient c) => c.badCertificateCallback = (_, _, _) => true;"
arch SEC-8 'no embedded web view' lib/core/auth/web.dart "import 'package:webview_flutter/webview_flutter.dart';"
arch SEC-8 'never SharedPreferences' lib/core/storage/prefs.dart "import 'package:shared_preferences/shared_preferences.dart';"
witness MNT-1 lint 'Formatted' lib/core/api/style.dart 'const  badly = "formatted";'
witness MNT-1 lint 'unused_local_variable' lib/core/api/unused.dart $'void f() {\n  final x = 1;\n}'
witness MNT-1 lint 'argument_type_not_assignable' lib/core/api/type.dart $'void f(int v) {}\n\nvoid g() => f(\'text\');'
perl -pi -e 's/^  dio: 5/  dio: ^5/' "$app/pubspec.yaml"
make -C "$app" lint >"$tmp/pin.log" 2>&1 && fail "MNT-2 : version flottante acceptée"
gq -F 'version not pinned exactly' "$tmp/pin.log" || { tail -5 "$tmp/pin.log"; fail "MNT-2 : rouge pour une autre raison"; }
restore
uncovered() { printf 'int unused(int v) {\n  var n = v;\n'; for i in $(seq "$1"); do printf '  n += %s;\n' "$i"; done; printf '  return n;\n}\n'; }
loads() { # <fichier de test> <bibliothèque> : un test qui charge la bibliothèque sans l'exécuter
  mkdir -p "$(dirname "$app/$1")"
  printf "import 'package:app/%s';\nimport 'package:flutter_test/flutter_test.dart';\n\nvoid main() => test('loads', () => expect(unused, isNotNull));\n" "$2" > "$app/$1"
}
loads test/core/auth/uncovered_test.dart core/auth/uncovered.dart
witness QLT-2 test 'session (lib/core/auth): ' lib/core/auth/uncovered.dart "$(uncovered 120)"
gq -F 'below the threshold' "$tmp/witness.log" || fail "QLT-2 : logique de session non couverte acceptée"
loads test/features/notes/domain/uncovered_test.dart features/notes/domain/uncovered.dart
witness QLT-2 test 'business logic (lib/features/*/application, data, domain): ' lib/features/notes/domain/uncovered.dart "$(uncovered 60)"
gq -F 'below the threshold' "$tmp/witness.log" || fail "QLT-2 : logique métier non couverte acceptée"
witness QLT-2 test 'is loaded by no test' lib/features/notes/application/orphan.dart 'int orphan() => 1;'
apk="$app/build/app/outputs/flutter-apk/app-production-release.apk"
[[ -f "$apk" ]] || fail "PRF-4 : paquet de make check absent"
(cd "$app" && dart run tool/bundle_size.dart "$apk") >/dev/null || fail "PRF-4 : taille au-delà de la référence enregistrée"
cp "$app/tool/bundle-reference.json" "$tmp/ref.json"
jq 'map_values(. * 0.8 | floor)' "$tmp/ref.json" > "$app/tool/bundle-reference.json"
(cd "$app" && dart run tool/bundle_size.dart "$apk") >"$tmp/size.log" 2>&1 && fail "PRF-4 : +25 % non détecté"
gq 'exceeds +20 %' "$tmp/size.log" || { cat "$tmp/size.log"; fail "PRF-4 : rouge pour une autre raison"; }
(cd "$app" && dart run tool/bundle_size.dart "$apk" --record && dart run tool/bundle_size.dart "$apk") >/dev/null || fail "PRF-4 : référence non enregistrée"
restore
fp="$(cd "$app" && dart run tool/bundle_size.dart "$apk" --fingerprint)"
cp "$apk" "$tmp/changed.apk"; printf 'x' > "$tmp/extra.txt"; (cd "$tmp" && zip -q changed.apk extra.txt)
[[ "$(cd "$app" && dart run tool/bundle_size.dart "$tmp/changed.apk" --fingerprint)" != "$fp" ]] || fail "MNT-2 : contenu modifié non détecté par l'empreinte"
perl -0pi -e 's/(  dio:\n(?:    .*\n)*?    version: )"[0-9.]+"/$1"4.0.0"/' "$client/pubspec.lock"
gq -F 'version: "4.0.0"' "$client/pubspec.lock" || fail "SEC-6 : témoin non planté"
make -C "$app" audit >"$tmp/audit.log" 2>&1 && fail "SEC-6 : dépendance vulnérable non détectée"
gq -i 'dio' "$tmp/audit.log" || { tail -10 "$tmp/audit.log"; fail "SEC-6 : rouge pour une autre raison"; }
restore
printf '{}\n' > "$app/tool/discontinued-allowed.json"
make -C "$app" audit >"$tmp/disc.log" 2>&1 && fail "SEC-6 : paquet abandonné accepté sans exception nommée"
gq -F 'is discontinued; replace it' "$tmp/disc.log" || { tail -5 "$tmp/disc.log"; fail "SEC-6 : rouge pour une autre raison"; }
restore
(cd "$app" && dart run tool/check_config.dart config/production.json API_BASE_URL=http://api.example.com) >"$tmp/cfg.log" 2>&1 && fail "MASVS-NETWORK-1 : http accepté en production à la construction"
gq -F 'API_BASE_URL must use https' "$tmp/cfg.log" || fail "MASVS-NETWORK-1 : rouge pour une autre raison"
# Codex ronde 2, C3 à C5 : le manifeste fusionné de l'application construite
# (greffons compris) est accepté par make build ; chaque écart est refusé.
merged="$(find "$app/build/app/intermediates/merged_manifests/productionRelease" -name AndroidManifest.xml | sed -n 1p)"
[[ -f "$merged" ]] || fail "MASVS-PLATFORM-1 : manifeste fusionné de make check absent"
(cd "$app" && dart run tool/check_manifest.dart --profile production) >/dev/null || fail "MASVS-PLATFORM-1 : manifeste fusionné refusé"
manifest_witness() { # <exigence> <motif attendu> <substitution perl>
  perl -0pe "$3" "$merged" > "$tmp/manifest.xml"
  cmp -s "$merged" "$tmp/manifest.xml" && fail "$1 : témoin de manifeste non planté ($3)"
  (cd "$app" && dart run tool/check_manifest.dart "$tmp/manifest.xml" config/production.json) >"$tmp/manifest.log" 2>&1 && fail "$1 : manifeste fautif accepté ($3)"
  gq -F "$2" "$tmp/manifest.log" || { cat "$tmp/manifest.log"; fail "$1 : rouge pour une autre raison"; }
}
manifest_witness MASVS-PRIVACY-1 'permission android.permission.CAMERA not allowed' 's#(<application\b)#<uses-permission android:name="android.permission.CAMERA" />\n    $1#'
manifest_witness MASVS-STORAGE-2 'android:allowBackup is true' 's#android:allowBackup="false"#android:allowBackup="true"#'
manifest_witness MASVS-STORAGE-2 'android:dataExtractionRules is absent' 's#\s*android:dataExtractionRules="[^"]*"##'
manifest_witness MASVS-PLATFORM-1 'exported activity com.example.Open' 's#(</application>)#    <activity android:name="com.example.Open" android:exported="true" />\n    $1#'
manifest_witness MASVS-PLATFORM-1 'exported service com.example.Bound' 's#(</application>)#    <service android:name="com.example.Bound"><intent-filter><action android:name="x" /></intent-filter></service>\n    $1#'
manifest_witness MASVS-PLATFORM-1 'the sign-in redirect must accept the scheme' 's#<data android:scheme="com\.example\.[^"]+" />#<data android:scheme="https" android:host="example.com" />#'
# Codex ronde 6, C1 (SEC-6) : la requête réelle à OSV retrouve un avis connu du
# SDK sur une ancienne version vulnérable (CVE-2022-3095, Dart 2.17.0 de
# Flutter 3.0.x), et la version figée en est exempte.
(cd "$app" && dart run tool/flutter_advisories.dart --flutter=3.0.0 --dart=2.17.0) >"$tmp/adv-old.log" 2>&1 && fail "SEC-6 : Dart 2.17.0 vulnérable non détecté"
gq -F 'Dart 2.17.0 (github.com/dart-lang/sdk) is affected by CVE-2022-3095' "$tmp/adv-old.log" || { cat "$tmp/adv-old.log"; fail "SEC-6 : avis CVE-2022-3095 non retrouvé"; }
(cd "$app" && dart run tool/flutter_advisories.dart) >"$tmp/adv-now.log" 2>&1 || { cat "$tmp/adv-now.log"; fail "SEC-6 : avis sur le SDK Flutter figé"; }
gq -F 'framework revision' "$tmp/adv-now.log" && gq -F 'engine revision' "$tmp/adv-now.log" || { cat "$tmp/adv-now.log"; fail "SEC-6 : révisions du SDK non interrogées"; }
# Codex ronde 3, C2 (SEC-6) : bibliothèques natives Android inventoriées par
# make build et analysées par osv-scanner ; une bibliothèque vulnérable connue
# plantée dans l'inventaire est refusée.
inventory="$app/build/audit/gradle.lockfile"
gq -E '^net\.openid:appauth:[0-9.]+=' "$inventory" && gq -E '^io\.flutter:' "$inventory" \
  || { head -20 "$inventory"; fail "SEC-6 : inventaire natif sans AppAuth Android ni moteur Flutter"; }
osv_image="$(sed -n 's/^OSV_IMAGE *:= *//p' "$app/Makefile")"
mkdir -p "$tmp/native"; cp "$inventory" "$tmp/native/gradle.lockfile"
printf 'com.google.code.gson:gson:2.8.5=productionReleaseRuntimeClasspath\n' >> "$tmp/native/gradle.lockfile"
docker run --rm -v "$tmp/native":/audit:ro "$osv_image" scan source --lockfile=/audit/gradle.lockfile >"$tmp/native.log" 2>&1 \
  && fail "SEC-6 : bibliothèque native vulnérable non détectée"
gq -F 'gson' "$tmp/native.log" || { tail -10 "$tmp/native.log"; fail "SEC-6 : rouge pour une autre raison"; }
scan() { local d="$tmp/scan"; rm -rf "$d"; mkdir "$d"; (cd "$p" && git ls-files -z | xargs -0 -I{} sh -c 'mkdir -p "$2/$(dirname "$1")" && cp "$1" "$2/$1"' _ {} "$d"); docker run --rm -v "$d:/repo:ro" zricethezav/gitleaks:v8.30.1 dir /repo --no-banner --redact >"$tmp/gitleaks.log" 2>&1; }
scan || { cat "$tmp/gitleaks.log"; fail "SEC-5 : secret signalé dans le rendu"; }
printf "const token = 'ghp_%s';\n" "aB3dE5gH7jK9mN1pQ3sT5vW7yZ9bC1dF3hJ5" > "$app/lib/core/config/secret.dart"; g "$p" add -A
scan && fail "SEC-5 : secret planté non détecté"
g "$p" reset -q --hard
ok "témoins rouges : frontières (import, relatif, export, conditionnel), couches, client généré, réseau, stockage, état global, point d'entrée (alias, préfixe), conteneur, listes, images, textes, couleurs, Material, print, TLS, vue web, SharedPreferences, format, analyse, typage, version flottante, couverture (session, métier, fichier non chargé), taille, empreinte, vulnérabilité, paquet abandonné, http en production, manifeste fusionné (permission, sauvegarde, composant ouvert, retour de connexion), bibliothèque native vulnérable, SDK Dart vulnérable (CVE-2022-3095), secret"

echo "═══ make dev : services, back et application ═══"
make -C "$p" dev >"$tmp/dev.log" 2>&1 & dev=$!; pids+=("$dev")
for _ in $(seq 1 120); do curl -sf http://localhost:8000/readyz >/dev/null 2>&1 && gq -F 'no Android emulator, iOS simulator or device found' "$tmp/dev.log" && break; kill -0 "$dev" 2>/dev/null || break; sleep 3; done
curl -sf http://localhost:8000/readyz >/dev/null || { tail -30 "$tmp/dev.log"; fail "make dev : back injoignable"; }
gq -F "no Android emulator, iOS simulator or device found" "$tmp/dev.log" || { tail -30 "$tmp/dev.log"; fail "make dev : l'application ne dit pas qu'il lui faut un appareil"; }
pkill -TERM -P "$dev" 2>/dev/null || true; kill "$dev" 2>/dev/null || true; stop_port 8000
for _ in $(seq 1 30); do lsof -nP -iTCP:8000 -sTCP:LISTEN >/dev/null 2>&1 || break; sleep 1; done
ok "make dev : back prêt sur 8000, l'application demande un émulateur, un simulateur ou un appareil"

echo "═══ CTR-5, AUT-5, PRV-1 : scénario de la paire contre le back Go et Keycloak ═══"
make -C "$p" infra-up >"$tmp/infra.log" 2>&1 || { tail -5 "$tmp/infra.log"; fail "services locaux non prêts"; }
make -C "$p/apps/api" dev >"$tmp/api.log" 2>&1 & api=$!; pids+=("$api")
for _ in $(seq 1 60); do curl -sf http://localhost:8000/readyz >/dev/null 2>&1 && break; sleep 2; done
# AUT-8 : un second émetteur (royaume app2, client mobile2) sur le fournisseur de
# développement, créé par son API d'administration ; l'application ne change pas.
idp="http://localhost:$(sed -n 's/^IDP_PORT=//p' "$p/.env")"
admin="$(curl -sf -d grant_type=password -d client_id=admin-cli -d "username=$(sed -n 's/^IDP_ADMIN_USER=//p' "$p/.env")" \
  --data-urlencode "password=$(sed -n 's/^IDP_ADMIN_PASSWORD=//p' "$p/.env")" "$idp/realms/master/protocol/openid-connect/token" | jq -r .access_token)"
[[ -n "$admin" && "$admin" != null ]] || fail "AUT-8 : administration du fournisseur injoignable"
jq -n --arg uri "$(jq -r .REDIRECT_SCHEME "$app/config/development.json")://auth/callback" '{realm: "app2", enabled: true, revokeRefreshToken: true, refreshTokenMaxReuse: 0,
  clients: [{clientId: "mobile2", publicClient: true, standardFlowEnabled: true, directAccessGrantsEnabled: false, redirectUris: [$uri], attributes: {"pkce.code.challenge.method": "S256"}}],
  users: [{username: "dana", enabled: true, email: "dana@example.test", emailVerified: true, firstName: "Dana", lastName: "Test", credentials: [{type: "password", value: "dev-only-dana", temporary: false}]}]}' > "$tmp/realm2.json"
curl -sf -o /dev/null -H "Authorization: Bearer $admin" -H 'Content-Type: application/json' --data @"$tmp/realm2.json" "$idp/admin/realms" || fail "AUT-8 : second royaume non créé"
make -C "$app" e2e E2E_DEFINES="--dart-define=E2E_OTHER_ISSUER=$idp/realms/app2 --dart-define=E2E_OTHER_CLIENT=mobile2 --dart-define=E2E_OTHER_USER=dana --dart-define=E2E_OTHER_PASSWORD=dev-only-dana" >"$tmp/e2e.log" 2>&1 \
  || { tail -40 "$tmp/e2e.log"; fail "CTR-5 : scénario en échec"; }
# Dans GitHub Actions, flutter test écrit « 🎉 4 tests passed. » au lieu de « +4: All tests passed! ».
gq -E '(\+4: All tests passed|(^|[^0-9])4 tests passed\.)' "$tmp/e2e.log" || { tail -10 "$tmp/e2e.log"; fail "CTR-5, AUT-8 : un scénario n'a pas tourné"; }
gq -F 'app-log: signed_in' "$tmp/e2e.log" || fail "PRV-1 : journaux de l'application non relevés"
grep 'app-log:' "$tmp/e2e.log" | gq -E 'alice|bob|dev-only|eyJ|Bearer ' && fail "PRV-1 : donnée personnelle ou jeton dans les journaux de l'application"
left="$(docker compose -p "$(make -s -C "$p" compose-project)" --env-file "$p/.env" -f "$p/infra/compose.yaml" exec -T postgres psql -U app -d app -tAc 'select count(*) from users' | tr -d '[:space:]')"
[[ "$left" == 1 ]] || fail "PRV-1 : $left comptes en base au lieu d'un seul, le compte supprimé a été recréé"
ok "connexion PKCE, note créée et listée, rotation, déconnexion et jeton révoqué refusé, suppression de compte ; second émetteur (AUT-8) ; journaux propres ; compte supprimé non recréé"
pkill -TERM -P "$api" 2>/dev/null || true; kill "$api" 2>/dev/null || true; stop_port 8000

echo "═══ MOD-1 : procédure d'ajout de feature exécutée, back compris ═══"
# Étape 1 : la feature tasks côté back, par la procédure du README du back Go
# (mêmes étapes que tests/unit/test-starter-go-api.sh), puis le client régénéré.
mapi="$p/apps/api"
cp -R "$mapi/internal/notes" "$mapi/internal/tasks"
for f in "$mapi"/internal/tasks/*.go "$mapi"/internal/tasks/queries.sql; do
  perl -pi -e 's/\bnotes\b/tasks/g; s#/v1/notes#/v1/tasks#g; s/notes_owner_created_id_idx/tasks_owner_created_id_idx/g' "$f"
done
perl -pe 's/notes/tasks/g' "$mapi/migrations/00003_notes.sql" > "$mapi/migrations/00004_tasks.sql"
perl -0pi -e 's#(  \# example:end\n)#$1  - engine: postgresql\n    schema: migrations\n    queries: internal/tasks/queries.sql\n    gen:\n      go:\n        <<: *go\n        package: tasks\n        out: internal/tasks\n#' "$mapi/sqlc.yaml"
perl -0pi -e 's#(\t// example:end\n)(\))#$1\t"api/internal/tasks"\n$2#; s#(\t// example:end\n)(\n\ta := &app)#$1\trouter.Handle(tasks.NewHandler(tasks.NewService(tasks.NewPostgres(pool)), userService, log).Routes()...)\n$2#' "$mapi/cmd/api/main.go"
perl -0pi -e 's#(\t// example:end\n)(\})#$1\t"GET /v1/tasks", "HEAD /v1/tasks", "POST /v1/tasks",\n\t"DELETE /v1/tasks/{id}", "GET /v1/tasks/{id}", "HEAD /v1/tasks/{id}", "PATCH /v1/tasks/{id}",\n$2#' "$mapi/cmd/api/main_test.go"
yq -i '.paths["/v1/tasks"] = .paths["/v1/notes"] | .paths["/v1/tasks/{id}"] = .paths["/v1/notes/{id}"]
  | .components.schemas.Task = .components.schemas.Note | .components.schemas.TaskPage = .components.schemas.NotePage
  | .components.schemas.TaskCreate = .components.schemas.NoteCreate | .components.schemas.TaskUpdate = .components.schemas.NoteUpdate
  | .components.parameters.TaskId = .components.parameters.NoteId
  | (.paths["/v1/tasks"], .paths["/v1/tasks/{id}"], .components.schemas.Task, .components.schemas.TaskPage, .components.schemas.TaskCreate, .components.schemas.TaskUpdate)
      |= (.. |= (select(tag == "!!str") |= (sub("#/components/schemas/Note", "#/components/schemas/Task") | sub("#/components/parameters/NoteId", "#/components/parameters/TaskId"))))
  | .paths["/v1/tasks"].get.operationId = "listTasks" | .paths["/v1/tasks"].post.operationId = "createTask"
  | .paths["/v1/tasks/{id}"].get.operationId = "getTask" | .paths["/v1/tasks/{id}"].patch.operationId = "updateTask"
  | .paths["/v1/tasks/{id}"].delete.operationId = "deleteTask"
  | .paths["/v1/tasks"].get.tags = ["tasks"] | .paths["/v1/tasks"].post.tags = ["tasks"]
  | .paths["/v1/tasks/{id}"].get.tags = ["tasks"] | .paths["/v1/tasks/{id}"].patch.tags = ["tasks"] | .paths["/v1/tasks/{id}"].delete.tags = ["tasks"]
  | .tags += [(.tags[] | select(.name == "notes") | .name = "tasks")]' "$mapi/openapi.yaml"
[[ "$(yq '[.paths["/v1/tasks"], .paths["/v1/tasks/{id}"]] | .. | select(tag == "!!str") | select(test("#/components/(schemas|parameters)/Note"))' "$mapi/openapi.yaml")" == "" ]] \
  || fail "MOD-1 : le contrat du domaine tasks renvoie encore aux schémas des notes"
make -C "$p" gen-client >"$tmp/mod1g.log" 2>&1 || { tail -5 "$tmp/mod1g.log"; fail "MOD-1 : make gen-client rouge"; }
make -C "$p" contract >"$tmp/mod-contract.log" 2>&1 || { tail -20 "$tmp/mod-contract.log"; fail "MOD-1 : le contrat étendu échoue au linter ou le client généré n'est pas à jour (étape 1 du README : routes, puis make gen-client)"; }
( cd "$mapi" && go tool sqlc generate && gofmt -w internal/tasks cmd/api ) >"$tmp/mod.log" 2>&1 || { cat "$tmp/mod.log"; fail "MOD-1 : make generate du nouveau domaine en échec"; }
[[ -f "$client/lib/src/api/tasks_api.dart" ]] || fail "MOD-1 : TasksApi non généré"
# Étape 2 : copie et renommage simples, fichiers et identifiants.
for d in lib/features test/features; do cp -R "$app/$d/notes" "$app/$d/tasks"; done
(cd "$app" && find lib/features/tasks test/features/tasks -type f -name '*note*' | while read -r f; do mv "$f" "$(dirname "$f")/$(basename "$f" | sed 's/notes/tasks/g; s/note/task/g')"; done)
find "$app/lib/features/tasks" "$app/test/features/tasks" -type f -exec perl -pi -e 's/notes/tasks/g; s/Notes/Tasks/g; s/note/task/g; s/Note/Task/g' {} +
# Étape 3 : textes, sous des clés tasks…
for l in en fr; do
  jq 'def ren: if type == "string" then gsub("notes"; "tasks") | gsub("Notes"; "Tasks") | gsub("note"; "task") | gsub("Note"; "Task") else . end;
    with_entries(select(.key | test("^@?notes"))) | with_entries(.key |= sub("notes"; "tasks") | .value |= ren)' "$app/lib/l10n/app_$l.arb" > "$tmp/tasks_$l.json"
  jq -s '.[0] + .[1]' "$app/lib/l10n/app_$l.arb" "$tmp/tasks_$l.json" > "$tmp/arb_$l.json"; cp "$tmp/arb_$l.json" "$app/lib/l10n/app_$l.arb"
done
# Étape 4 : routes et entrée de navigation, hors des marques de l'exemple.
perl -0pi -e "s#// example:begin\nimport 'package:app/features/notes#import 'package:app/features/tasks/presentation/task_editor_screen.dart';\nimport 'package:app/features/tasks/presentation/tasks_screen.dart';\n// example:begin\nimport 'package:app/features/notes#; s#(          // example:begin\n          GoRoute\(\n            path: NotesScreen.path,)#          GoRoute(\n            path: TasksScreen.path,\n            builder: (context, state) => const TasksScreen(),\n            routes: [\n              GoRoute(path: 'new', builder: (context, state) => const TaskEditorScreen()),\n              GoRoute(path: ':id', builder: (context, state) => TaskEditorScreen(taskId: state.pathParameters['id'])),\n            ],\n          ),\n\$1#" "$app/lib/app/router.dart"
perl -0pi -e "s#(                  // example:begin\n                  _Destination\()#                  _Destination(\n                    path: '/tasks',\n                    label: l10n.tasksListTitle,\n                    icon: LucideIcons.listChecks,\n                    location: location,\n                  ),\n\$1#" "$app/lib/app/shell.dart"
gq TasksScreen "$app/lib/app/router.dart" && gq "'/tasks'" "$app/lib/app/shell.dart" || fail "MOD-1 : route ou navigation non ajoutée"
(cd "$app" && dart format lib test >/dev/null)
make -C "$p" check >"$tmp/mod1.log" 2>&1 || { tail -40 "$tmp/mod1.log"; fail "MOD-1 : make check racine rouge après l'ajout de la feature"; }
gq -F 'VERDICT CTR-4 pass' "$tmp/mod1.log" && gq -F 'same content on two builds' "$tmp/mod1.log" || fail "MOD-1 : make check racine incomplet"
# Étape 6 : la feature contre le back (création, liste, modification, suppression)
# par le client généré et la session de l'application.
cat > "$app/e2e/tasks_test.dart" <<'DART'
import 'package:api_client/api_client.dart' as api;
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app/app/composition.dart';
import 'package:app/core/api/api_providers.dart';
import 'package:app/core/auth/oidc.dart';
import 'package:app/core/auth/session.dart';
import 'package:app/core/config/app_config.dart';

import 'pair_test.dart' show MemoryStore;
import 'support/form_browser.dart';

void main() {
  test('tasks: created, listed, changed and deleted against the back', () async {
    final config = AppConfig.fromEnvironment();
    final session = Session(
      config: config,
      agent: FormBrowser(user: 'alice', password: 'dev-only-alice'),
      store: MemoryStore(),
      oidc: OidcClient(http: Dio(BaseOptions(validateStatus: (_) => true))),
    );
    await session.restore();
    expect(await session.signIn(), SignInResult.signedIn);
    final container = ProviderContainer(overrides: compose(config, session: session));
    final tasks = container.read(apiClientProvider).getTasksApi();
    final created = (await tasks.createTask(taskCreate: api.TaskCreate((b) => b..title = 'Task one'))).data!;
    final page = (await tasks.listTasks()).data!;
    expect(page.items.map((t) => t.id), contains(created.id));
    final changed = (await tasks.updateTask(id: created.id, taskUpdate: api.TaskUpdate((b) => b..title = 'Task two'))).data!;
    expect(changed.title, 'Task two');
    await tasks.deleteTask(id: created.id);
    final after = (await tasks.listTasks()).data!;
    expect(after.items.map((t) => t.id), isNot(contains(created.id)));
    await session.signOut();
    container.dispose();
  });
}
DART
make -C "$mapi" dev >"$tmp/api2.log" 2>&1 & api=$!; pids+=("$api")
for _ in $(seq 1 60); do curl -sf http://localhost:8000/readyz >/dev/null 2>&1 && break; sleep 2; done
(cd "$app" && set -a && . "$p/.env" && set +a && flutter test e2e/tasks_test.dart --dart-define-from-file=config/development.json \
  --dart-define=API_BASE_URL="$PUBLIC_BASE_URL" --dart-define=OIDC_ISSUER="$OIDC_ISSUER" --dart-define=OIDC_CLIENT_ID="$OIDC_CLIENT_ID") >"$tmp/tasks.log" 2>&1 \
  || { tail -30 "$tmp/tasks.log"; fail "MOD-1 : la feature ajoutée échoue contre le back"; }
pkill -TERM -P "$api" 2>/dev/null || true; kill "$api" 2>/dev/null || true; stop_port 8000
g "$p" reset -q --hard; g "$p" clean -fdq -- apps/mobile apps/api packages/api-client/lib
ok "feature tasks ajoutée en suivant les README (back Go et front) : make check racine vert, création, liste, modification et suppression contre le back"

echo "═══ remove-example sur une paire neuve ═══"
render pair2 pair2 back_tech=go; isolate "$tmp/pair2"; p="$tmp/pair2"; app="$p/apps/mobile"; client="$p/packages/api-client"
make -C "$p" remove-example >"$tmp/rm.log" 2>&1 || { tail -20 "$tmp/rm.log"; g "$p" status --short | sed -n '1,20p'; fail "remove-example en échec"; }
[[ ! -e "$app/lib/features/notes" && ! -e "$app/test/features/notes" ]] || fail "remove-example : la feature notes reste"
gq -rE "features/notes|NotesScreen|notesListTitle" "$app/lib" "$app/test" "$app/e2e" && fail "remove-example : l'exemple reste cité"
[[ ! -e "$client/lib/src/api/notes_api.dart" ]] || fail "remove-example : client non régénéré"
gq -F "homePath = '/profile'" "$app/lib/app/router.dart" || fail "remove-example : l'accueil vise encore les notes"
make -C "$p" check >"$tmp/check2.log" 2>&1 || { tail -40 "$tmp/check2.log"; fail "remove-example : make check rouge"; }
gq -F 'profile core' "$tmp/check2.log" || fail "remove-example : profil core non déduit"
ok "exemple retiré (front, back, contrat, client), make check vert en profil core"

echo "═══ Front seul : contrat sans back, client, make check, retrait de l'exemple ═══"
fa="$tmp/front-alone"; isolate "$fa"
[[ -f "$fa/apps/api/openapi.yaml" && ! -f "$fa/apps/api/Makefile" && -f "$fa/packages/api-client/lib/api_client.dart" ]] || fail "front seul : contrat ou client absent"
make -C "$fa" gen-client >"$tmp/fa-gen.log" 2>&1 || { tail -5 "$tmp/fa-gen.log"; fail "front seul : make gen-client rouge"; }
[[ -z "$(g "$fa" status --porcelain)" ]] || { g "$fa" status --short; fail "front seul : make gen-client laisse une différence"; }
make -C "$fa" check >"$tmp/fa-check.log" 2>&1 || { tail -40 "$tmp/fa-check.log"; fail "front seul : make check rouge"; }
make -C "$fa" remove-example >"$tmp/fa-rm.log" 2>&1 || { tail -20 "$tmp/fa-rm.log"; fail "front seul : remove-example en échec"; }
gq '/v1/notes' "$fa/apps/api/openapi.yaml" && fail "front seul : notes reste au contrat"
make -C "$fa" check >"$tmp/fa-check2.log" 2>&1 || { tail -40 "$tmp/fa-check2.log"; fail "front seul : make check rouge après remove-example"; }
ok "front seul : contrat et client présents, gen-client sans différence, make check vert avant et après le retrait de l'exemple"
echo "✅ test-starter-flutter-app PASS (volet réel compris)"
finished=1
