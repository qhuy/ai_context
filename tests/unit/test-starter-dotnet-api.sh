#!/bin/bash
# test-starter-dotnet-api.sh — core/starter-dotnet-api (lot 5 du cahier « socles
# techniques ») : le socle back .NET rendu par `copier copy` (back_tech=dotnet,
# starter_code=true), exigence par exigence.
#
# Volet hors ligne (.NET SDK, copier, make, jq, yq ; paquets NuGet téléchargés au
# besoin) :
#   Pile (§ 7), contenu minimal, ARC-1 (structure du preset), ARC-2 et ARC-3
#   (contrôles d'architecture et leurs témoins), SEC-2 (SQL concaténé, témoin),
#   REU-1 (briques uniques), MNT-1 (make lint sans avertissement), MNT-2 (versions
#   figées, verrouillage, Dependabot), MNT-3 et MOD-1 (README), SEC-8 (chaque
#   preuve de docs/security-baseline.md existe), EXP-1 (Dockerfile, guide,
#   variables), compatibilité Copier du référentiel.
# Volet réel (AIC_STARTER_LIVE=1, Docker) : make check vert sur un rendu neuf
#   (QLT-1 : formatage, analyse, frontières, tests unitaires et d'intégration sur
#   PostgreSQL, couverture, construction, image, vulnérabilités, conformité CTR-4),
#   make check sans .NET sur le poste (image d'outils), make dev (connexion réelle
#   par Keycloak, note créée par la session web), CTR-4 (suite en mode run contre
#   le back de make dev), DAT-1 (make migrate deux fois), témoins QLT-2 (seuil de
#   couverture), SEC-6 (dépendance vulnérable), SEC-5 (secret planté),
#   remove-example (back seul puis paire, profil core, témoin
#   CONFORMANCE_PROFILE=full rouge), MOD-1 (procédure d'ajout de domaine du README
#   exécutée).
# AIC_STARTER_REQUIRE_TOOLS=1 (CI) : un prérequis absent fait échouer le test.
# Chaque conteneur, réseau, volume et image créés par ce test sont retirés à la
# sortie, réussite ou échec (fonction cleanup).
# registre: modules=code-de-depart,rendu-et-regles,cadre-agents plus=tests/unit/test-starter-go-api.sh audit=live

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "✗ $1" >&2; exit 1; }
ok() { echo "  ✓ $1"; }
gq() { grep "$@" >/dev/null; }
# show <n> <journal> : les tests en échec, puis les n dernières lignes.
show() { grep -A 12 '^failed ' "$2" | sed -n '1,60p' || true; tail -n "$1" "$2"; }

require="${AIC_STARTER_REQUIRE_TOOLS:-0}"
for bin in copier dotnet make jq yq git perl; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    [[ "$require" == 1 ]] && fail "prérequis absent : $bin (AIC_STARTER_REQUIRE_TOOLS=1)"
    echo "⏭️  test-starter-dotnet-api SKIP ($bin absent)"; exit 0
  fi
done
# Le SDK de global.json, pas n'importe quel dotnet : sans lui, chaque cible du back
# passerait par l'image d'outils et démarrerait PostgreSQL hors volet réel.
if ! ( cd "$repo_root/template/apps/{% if back_tech == 'dotnet' %}api{% endif %}" && dotnet --version ) >/dev/null 2>&1; then
  [[ "$require" == 1 ]] && fail "prérequis absent : SDK .NET de apps/api/global.json (AIC_STARTER_REQUIRE_TOOLS=1)"
  echo "⏭️  test-starter-dotnet-api SKIP (SDK .NET de global.json absent)"; exit 0
fi
live="${AIC_STARTER_LIVE:-0}"
has_docker=0
if command -v docker >/dev/null 2>&1 && [[ "$(docker info --format '{{.OSType}}' 2>/dev/null)" == linux ]] && docker compose version >/dev/null 2>&1; then has_docker=1; fi
[[ "$live" != 1 || "$has_docker" -eq 1 ]] || fail "AIC_STARTER_LIVE=1 demande Docker avec Compose v2"
[[ "$require" != 1 || "$has_docker" -eq 1 ]] || fail "prérequis absent : Docker (AIC_STARTER_REQUIRE_TOOLS=1)"

unset DATABASE_URL TEST_DATABASE_URL COMPOSE_PROJECT_NAME POSTGRES_PORT
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1 DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1 DOTNET_CLI_UI_LANGUAGE=en
# Les commits de ce test ne lancent pas la maintenance automatique de git : elle
# recompacte les objets pendant que copier clone le dépôt (échec « failed to copy file »).
export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=maintenance.auto GIT_CONFIG_VALUE_0=false GIT_CONFIG_KEY_1=gc.auto GIT_CONFIG_VALUE_1=0
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-starter-dotnet.XXXXXX")"
rendered=()
# Tout projet rendu est nettoyé, volet réel ou non, réussite, échec ou interruption :
# conteneurs attachés à son réseau (image d'outils, image testée), services Compose et
# leurs volumes, images construites. Seuls des noms propres à ce test sont visés.
cleanup() {
  local p name net
  jobs -p | xargs kill >/dev/null 2>&1 || true
  [[ "$has_docker" -eq 0 ]] || for p in ${rendered[@]+"${rendered[@]}"}; do
    [[ -f "$p/starter.mk" ]] || continue
    name="$(basename "$p")"
    net="$(make -s -C "$p" compose-project 2>/dev/null)_default"
    docker ps -aq --filter "network=$net" | xargs docker rm -fv >/dev/null 2>&1 || true
    docker rm -fv "$name-api-toolchain-dev" >/dev/null 2>&1 || true
    [[ -f "$p/.env" ]] || cp "$p/.env.example" "$p/.env"
    docker compose -p "$(make -s -C "$p" compose-project 2>/dev/null)" --env-file "$p/.env" -f "$p/infra/compose.yaml" down -v >/dev/null 2>&1 || true
    docker image rm -f "$name-api:local" "$name-api:perf-base" "$name-api-toolchain" >/dev/null 2>&1 || true
  done
  chmod -R u+w "$tmp" 2>/dev/null || true
  # Après une interruption, une commande peut encore écrire un instant.
  rm -rf "$tmp" 2>/dev/null || { sleep 3; rm -rf "$tmp" 2>/dev/null || true; }
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

src="$tmp/src"
mkdir -p "$src"
cp "$repo_root/copier.yml" "$src/copier.yml"
cp -R "$repo_root/template" "$src/template"
tpl_net="$repo_root/template/apps/{% if back_tech == 'dotnet' %}api{% endif %}"
render() { # <nom> [clé=valeur...]
  local name="$1"; shift
  local data=() kv
  for kv in "$@"; do data+=(--data "$kv"); done
  copier copy --defaults --trust --data project_name="$name" --data back_tech=dotnet --data starter_code=true \
    ${data[@]+"${data[@]}"} "$src" "$tmp/$name" >"$tmp/$name.render.log" 2>&1 \
    || { sed -n '1,30p' "$tmp/$name.render.log"; fail "$name : rendu copier échoué"; }
  rendered+=("$tmp/$name")
}
render net-alone front_tech=none
p="$tmp/net-alone"
api="$p/apps/api"

echo "═══ Contenu minimal et ARC-1 : structure du preset tech-dotnet.md ═══"
# Fichiers rendus = fichiers du dossier de la techno (README.md.jinja rendu en README.md).
want="$( (cd "$tpl_net" && find . -type f) | sed -e 's#^\./##' -e 's#\.jinja$##' | sort | tr '\n' ' ')"
got="$( (cd "$api" && find . -type f -not -name openapi.yaml) | sed 's#^\./##' | sort | tr '\n' ' ')"
[[ "$got" == "$want" ]] || fail "apps/api ne contient pas exactement le socle :
  obtenu  : $got
  attendu : $want"
cmp -s "$api/openapi.yaml" "$repo_root/template/apps/api/openapi.yaml" || fail "le contrat rendu diverge du contrat commun du lot 2"
rules="$p/.ai/rules/tech-dotnet.md"
[[ -f "$rules" ]] || fail "preset tech-dotnet.md absent du rendu"
# Section « Structure des dossiers » du preset : chaque entrée existe dans le socle,
# rien d'autre n'y figure.
sed -n '/^## Structure des dossiers/,/^## /p' "$rules" > "$tmp/structure.md"
for entry in 'src/<Api>/Program.cs' 'src/<Api>/Modules/<Module>/' 'src/<Api>/Auth/' 'src/<Api>/Platform/' 'src/<Api>/SharedKernel/' \
  'src/<Api>/Migrations/' 'tests/<Api>.Tests/' 'Domains/' 'Applications/UseCases/' 'Applications/Ports/' 'Applications/Presentation/' \
  'Applications/Policies/' 'Applications/Exceptions/' 'Applications/Shared/' 'Infrastructures/'; do
  gq -F "\`$entry\`" "$tmp/structure.md" || fail "ARC-1 : le preset ne nomme plus $entry (structure à revoir)"
done
dirs_of() { (cd "$1" && find . -mindepth 1 -maxdepth 1 -type d) | sed 's#^\./##' | sort | tr '\n' ' '; }
[[ "$(dirs_of "$api")" == "src tests " ]] || fail "ARC-1 : dossiers de premier niveau « $(dirs_of "$api") », attendu « src tests »"
[[ "$(dirs_of "$api/src")" == "Api " && "$(dirs_of "$api/tests")" == "Api.Tests " ]] || fail "ARC-1 : src/Api et tests/Api.Tests uniques attendus"
[[ "$(dirs_of "$api/src/Api")" == "Auth Migrations Modules Platform SharedKernel " ]] \
  || fail "ARC-1 : src/Api contient « $(dirs_of "$api/src/Api") », attendu « Auth Migrations Modules Platform SharedKernel »"
[[ -f "$api/src/Api/Program.cs" ]] || fail "ARC-1 : src/Api/Program.cs (point d'entrée unique) absent"
modules=""
for d in "$api"/src/Api/Modules/*/; do
  name="$(basename "$d")"
  modules="$modules $name"
  [[ "$(dirs_of "$d")" == "Applications Domains Infrastructures " ]] || fail "ARC-1 : module $name : « $(dirs_of "$d") », attendu « Applications Domains Infrastructures »"
  for sub in $(dirs_of "$d/Applications"); do
    case "$sub" in UseCases|Ports|Presentation|Policies|Exceptions|Shared|AdminApi|Partner|Workers|MessageHandlers) ;;
      *) fail "ARC-1 : module $name : Applications/$sub absent du preset" ;; esac
  done
  for sub in UseCases Ports Presentation; do
    ls "$d/Applications/$sub"/*.cs >/dev/null 2>&1 || fail "ARC-1 : module $name sans Applications/$sub"
  done
  ls "$d/Domains"/*.cs "$d/Infrastructures"/*.cs >/dev/null 2>&1 || fail "ARC-1 : module $name sans Domains ou Infrastructures"
  ls "$api/tests/Api.Tests/Modules/$name"/*Tests.cs >/dev/null 2>&1 || fail "ARC-4 : module $name sans test"
done
[[ "$modules" == " Notes Users" ]] || fail "ARC-1 : modules « $modules », attendu Notes et Users"
ls "$api"/src/Api/Migrations/*.sql >/dev/null 2>&1 || fail "ARC-1 : Migrations/ sans script SQL"
# Briques du contenu minimal (§ 7), chacune à son endroit.
brick() { gq -E "$2" "$api/src/Api/$1" || fail "contenu minimal : $3 absent de src/Api/$1"; }
brick Platform/Configuration/AppConfig.cs 'public static AppConfig Load\(' "configuration validée au démarrage"
brick Platform/Web/HttpServer.cs 'RequestHeadersTimeout' "serveur avec délais"
brick Platform/Web/HttpServer.cs 'ShutdownTimeout' "arrêt propre"
brick Platform/Web/Middlewares.cs 'class RequestIdMiddleware' "middleware identifiant de requête"
brick Platform/Web/Middlewares.cs 'class AccessLogMiddleware' "middleware journal"
brick Platform/Web/Middlewares.cs 'class RecoveryMiddleware' "middleware reprise sur erreur"
brick Platform/Web/Middlewares.cs 'class SecurityHeadersMiddleware' "middleware en-têtes de sécurité"
brick Platform/Web/Middlewares.cs 'class CorsMiddleware' "middleware CORS"
brick Platform/Web/Middlewares.cs 'class BodyLimitMiddleware' "middleware taille de corps"
brick Platform/Web/RateLimiter.cs 'class RateLimiter' "limitation de débit"
brick Platform/Errors/Problems.cs 'application/problem\+json' "réponses d'erreur unifiées"
brick Auth/AccessAuthorization.cs 'class AccessAuthorizationHandler' "authentification et droits"
brick Platform/Web/Health.cs '"/healthz"' "santé"
brick Platform/Web/Health.cs '"/readyz"' "disponibilité"
brick Platform/Database/Migrator.cs 'class Migrator' "migrations"
gq 'chiseled' "$api/Dockerfile" || fail "contenu minimal : Dockerfile sans image d'exécution réduite"
ok "apps/api = exactement le socle ; dossiers du preset (Program.cs, SharedKernel, Platform, Auth, Migrations, modules en couches) ; seize briques du contenu minimal"

echo "═══ Pile (§ 7) et MNT-2 : outils imposés, versions figées ═══"
gq -F 'Sdk="Microsoft.NET.Sdk.Web"' "$api/src/Api/Api.csproj" || fail "pile : src/Api n'est pas un projet ASP.NET Core"
for pkg in Dapper Npgsql Microsoft.AspNetCore.Authentication.JwtBearer xunit.v3 TngTech.ArchUnitNET.xUnitV3 coverlet.MTP; do
  gq -E "<PackageVersion Include=\"$pkg\" Version=\"[0-9]+\.[0-9]+\.[0-9]+\" />" "$api/Directory.Packages.props" || fail "pile : $pkg non figé dans Directory.Packages.props"
done
gq -F '<ManagePackageVersionsCentrally>true</ManagePackageVersionsCentrally>' "$api/Directory.Packages.props" || fail "MNT-2 : versions NuGet non centralisées"
gq -E '<PackageReference Include="[^"]+" Version=' "$api"/src/Api/Api.csproj "$api"/tests/Api.Tests/Api.Tests.csproj && fail "MNT-2 : version de paquet hors de Directory.Packages.props"
for heavy in Microsoft.EntityFrameworkCore MediatR AutoMapper Swashbuckle FluentValidation Serilog Newtonsoft.Json; do
  gq -F "\"$heavy" "$api/src/Api/packages.lock.json" && fail "pile : dépendance $heavy (ORM, médiateur ou cadre) dans l'API"
done
for lock in src/Api/packages.lock.json tests/Api.Tests/packages.lock.json; do
  [[ -s "$api/$lock" ]] || fail "MNT-2 : $lock absent"
done
gq -F '<RestorePackagesWithLockFile>true</RestorePackagesWithLockFile>' "$api/Directory.Build.props" || fail "MNT-2 : verrouillage NuGet non imposé"
gq -F '<TreatWarningsAsErrors>true</TreatWarningsAsErrors>' "$api/Directory.Build.props" || fail "MNT-1 : avertissements non traités en erreurs"
gq -F '<Nullable>enable</Nullable>' "$api/Directory.Build.props" || fail "MNT-1 : types de référence nullables non activés"
[[ "$(jq -r .sdk.version "$api/global.json")" =~ ^10\.0\.[0-9]+$ ]] || fail "MNT-2 : SDK .NET non figé dans global.json"
grep -hE '^FROM |^COPY --from=[^ ]+:' "$api/Dockerfile" "$api/Dockerfile.toolchain" | gq -vE '@sha256:[0-9a-f]{64}' && fail "MNT-2 : image non figée par empreinte"
gq -F 'package-ecosystem: nuget' "$p/.github/dependabot.yml" || fail "MNT-2 : Dependabot ne suit pas les paquets NuGet"
gq -F 'package-ecosystem: docker' "$p/.github/dependabot.yml" || fail "MNT-2 : Dependabot ne suit pas le Dockerfile"
gq -F '<clear />' "$api/NuGet.config" || fail "MNT-2 : sources NuGet non fixées (NuGet.config)"
ok "ASP.NET Core + Dapper + Npgsql + JwtBearer + xUnit, versions centralisées et figées, verrous NuGet, SDK figé, images par empreinte, Dependabot nuget et docker"

echo "═══ REU-1 : briques transverses uniques ═══"
unique() { # <motif> <fichier attendu> <brique>
  local files; files="$(cd "$api/src/Api" && grep -rlE "$1" --include='*.cs' . | sed 's#^\./##' | sort | tr '\n' ' ')"
  [[ "$files" == "$2 " ]] || fail "REU-1 : $3 écrite ailleurs que dans $2 : $files"
}
unique 'application/problem\+json' Platform/Errors/Problems.cs "réponse d'erreur"
unique 'Base64Url\.EncodeToString\(JsonSerializer|static class CursorPage' Platform/Paging/CursorPage.cs "pagination"
unique 'Body\.ReadAsync|ReadFromJsonAsync|ReadFormAsync' Platform/Validation/JsonInput.cs "validation d'entrée"
unique 'BeginTransactionAsync' Platform/Database/Database.cs "transaction"
ok "erreurs, pagination, validation et transaction : une implémentation chacune dans Platform"

echo "═══ MNT-1, ARC-2, ARC-3, SEC-2 : make lint et ses témoins ═══"
make -s -C "$api" lint >"$tmp/lint.log" 2>&1 || { show 40 "$tmp/lint.log"; fail "MNT-1 : make lint rouge sur un rendu neuf"; }
gq -E '0 Warning\(s\)' "$tmp/lint.log" && gq -E '0 Error\(s\)' "$tmp/lint.log" || { show 20 "$tmp/lint.log"; fail "MNT-1 : la construction de make lint n'a pas rendu « 0 Warning(s) »"; }
gq -F 'Passed!' "$tmp/lint.log" || fail "MNT-1 : les contrôles d'architecture n'ont pas tourné dans make lint"
# witness <nom> <fichier> <ligne ajoutée dans la classe> <motif attendu dans l'échec>
witness() {
  local f="$api/$2"
  cp "$f" "$tmp/witness.bak"
  # La ligne témoin est ajoutée juste avant la dernière accolade du fichier (fin de la dernière classe).
  LINE="$3" perl -0pi -e 's/\}\s*\z/    $ENV{LINE}\n}\n/' "$f"
  gq -F "$3" "$f" || fail "témoin $1 : ligne non plantée (le fichier ne finit pas par une accolade)"
  # Ou une ligne du fichier remplacée (5e et 6e arguments), motif attendu en 7e.
  if [[ $# -eq 7 ]]; then
    FROM="$5" TO="$6" perl -0pi -e 's/\Q$ENV{FROM}\E/$ENV{TO}/' "$f"
    gq -F "$6" "$f" || fail "témoin $1 : faute non plantée"
    set -- "$1" "$2" "$3" "$7"
  fi
  # Le témoin doit atteindre son contrôle, pas la mise en forme.
  ( cd "$api" && dotnet format Api.slnx --include "$2" -v q ) >/dev/null 2>&1 || true
  ( cd "$api" && dotnet build src/Api -c Release --nologo -v q ) >"$tmp/witness-build-$1.log" 2>&1 \
    || { cp "$tmp/witness.bak" "$f"; show 20 "$tmp/witness-build-$1.log"; fail "témoin $1 : le code planté doit compiler sans avertissement"; }
  if make -s -C "$api" lint >"$tmp/witness-$1.log" 2>&1; then cp "$tmp/witness.bak" "$f"; fail "témoin $1 : make lint reste vert"; fi
  gq -E "$4" "$tmp/witness-$1.log" || { cp "$tmp/witness.bak" "$f"; show 30 "$tmp/witness-$1.log"; fail "témoin $1 : échec attendu sur « $4 »"; }
  cp "$tmp/witness.bak" "$f"
}
witness domain-import src/Api/Modules/Users/Applications/UseCases/RegisterUserUseCase.cs \
  'internal static string Witness(Api.Modules.Notes.Domains.Note note) => note.Title;' 'ModulesReachOthersOnlyThroughTheirSharedContract'
witness mutable-static src/Api/Modules/Notes/Applications/UseCases/ListNotesUseCase.cs \
  'internal static int WitnessCounter = 1;' 'NoMutableStaticState'
witness sql-concat src/Api/Modules/Notes/Infrastructures/PostgresNoteStore.cs \
  'internal static Dapper.CommandDefinition Witness(string id) => new("DELETE FROM notes WHERE id = '"'"'" + id + "'"'"'");' 'NoSqlBuiltByConcatenation'
witness usecase-aspnet src/Api/Modules/Notes/Applications/UseCases/CreateNoteUseCase.cs \
  'internal static int Witness(Microsoft.AspNetCore.Http.HttpContext context) => context.Response.StatusCode;' 'UseCasesIgnoreHttpAndStorage'
witness presentation-npgsql src/Api/Modules/Notes/Applications/Presentation/NotesEndpoints.cs \
  'internal static string Witness(Npgsql.NpgsqlException error) => error.Message;' 'PresentationIgnoresStorage'
witness unwired-port src/Api/Modules/Notes/Applications/Ports/INoteStore.cs \
  'internal interface IWitnessPort { }' 'EveryPortIsWired'
witness port-storage src/Api/Modules/Notes/Applications/Ports/INoteStore.cs \
  'static string Witness(Npgsql.NpgsqlException error) => error.Message;' 'UseCasesIgnoreHttpAndStorage'
witness domain-platform src/Api/Modules/Users/Domains/User.cs \
  'internal static string Witness(Api.Platform.Configuration.AppConfig config) => config.LogLevel;' 'DomainsDependOnNothingElse'
witness infrastructure-http src/Api/Modules/Notes/Infrastructures/PostgresNoteStore.cs \
  'internal static int Witness(Microsoft.AspNetCore.Http.HttpContext context) => context.Response.StatusCode;' 'InfrastructuresHoldNoHttpNorUseCase'
witness platform-module src/Api/Platform/Web/JsonResults.cs \
  'internal static string Witness(Api.Modules.Notes.Domains.Note note) => note.Title;' 'PlatformAndAuthIgnoreModules'
witness static-collection src/Api/Modules/Notes/Applications/UseCases/ListNotesUseCase.cs \
  'internal static readonly List<int> WitnessCache = [];' 'NoMutableStaticState'
witness sql-named src/Api/Modules/Notes/Infrastructures/PostgresNoteStore.cs \
  'internal static Dapper.CommandDefinition Witness(string id) => new(parameters: null, commandText: string.Concat("DELETE FROM notes WHERE id = ", id));' 'NoSqlBuiltByConcatenation'
witness sql-migrator src/Api/Platform/Database/Migrator.cs \
  'internal static Task Witness(NpgsqlConnection connection, string version) => ExecuteAsync(connection, null, "DELETE FROM schema_migrations WHERE version = " + version, default);' 'NoSqlBuiltByConcatenation'
witness route-outside-contract src/Api/Platform/Web/Health.cs \
  'internal static void Witness() { }' '' 'routes.Add("GET", "/readyz", Access.Public, ReadyAsync, limiter);' 'routes.Add("GET", "/readyz", Access.Public, ReadyAsync, limiter); routes.Add("GET", "/debug", Access.Public, () => JsonResults.NoContent());' 'SingleEntryPointWiresTheContract'
witness role-outside-contract src/Api/Modules/Notes/Applications/Presentation/NotesEndpoints.cs \
  'internal static void Witness() { }' '' 'var user = Access.ForRole("user");' 'var user = Access.ForRole("admin");' 'access rule differs from the contract'
witness predictable-random src/Api/Auth/WebSessions.cs \
  'internal static void Witness() { }' '' 'RandomNumberGenerator.GetBytes(bytes)' 'Guid.NewGuid().ToByteArray()' 'RandomValuesComeOnlyFromTheCryptographicGenerator'
make -s -C "$api" lint >/dev/null 2>&1 || fail "les témoins n'ont pas été retirés proprement"
ok "make lint : 0 avertissement ; témoins qui compilent, tous détectés : import entre modules (ARC-2), état statique mutable (ARC-3), SQL concaténé (SEC-2), cas d'usage qui touche HTTP, port et présentation qui touchent le stockage, port non câblé (ARC-3), domaine qui touche Platform, stockage qui touche HTTP, Platform qui touche un module, collection statique, SQL concaténé en argument nommé et dans le migrateur, route absente du contrat, droit différent du contrat, générateur prévisible"

echo "═══ Tests sans base : unitaires, intégration annoncée sautée ═══"
( cd "$api" && dotnet test --project tests/Api.Tests -c Release --nologo ) >"$tmp/unit.log" 2>&1 || { show 40 "$tmp/unit.log"; fail "tests unitaires rouges"; }
gq -E 'skipped: [1-9]|Skipped: [1-9]' "$tmp/unit.log" || { show 10 "$tmp/unit.log"; fail "DAT-2 : sans base, les tests d'intégration doivent être annoncés sautés"; }
( cd "$api" && REQUIRE_DB=1 dotnet test --project tests/Api.Tests -c Release --nologo --filter 'FullyQualifiedName~Modules.Users' ) >"$tmp/require-db.log" 2>&1 \
  && fail "DAT-2 : REQUIRE_DB=1 sans base doit échouer, pas sauter"
gq 'TEST_DATABASE_URL is required' "$tmp/require-db.log" || { show 20 "$tmp/require-db.log"; fail "DAT-2 : message d'absence de base attendu"; }
ok "dotnet test vert hors base, intégration annoncée sautée ; REQUIRE_DB=1 (posé par make test) refuse de sauter les tests d'intégration"

echo "═══ SEC-8 : docs/security-baseline.md, chaque preuve existe ═══"
# Les exigences de niveau 2 de l'OWASP ASVS 4.0.3 (colonne L2 non vide des
# chapitres V1 à V14, https://github.com/OWASP/ASVS/tree/v4.0.3/4.0/en) : le
# document doit les porter toutes, chacune une fois (même liste que le socle Go).
asvs_l2="$(sed -n '/^asvs_l2="/,/^"/p' "$repo_root/tests/unit/test-starter-go-api.sh" | sed '1s/^asvs_l2="//; $d')"
[[ "$(tr -s ' \n' '\n\n' <<<"$asvs_l2" | grep -c .)" == 259 ]] || fail "SEC-8 : liste ASVS de référence illisible"
check_baseline() { # <projet> <mention>
  local doc="$1/docs/security-baseline.md" rows=0 line proofs proof file fn cid cname
  [[ -f "$doc" ]] || fail "SEC-8 : docs/security-baseline.md absent"
  gq -F '## Back (apps/api, .NET)' "$doc" || fail "SEC-8 : section du back .NET absente"
  while IFS= read -r line; do
    rows=$((rows + 1))
    proofs="$(cut -d'|' -f4 <<<"$line")"
    if gq -F "$2" <<<"$proofs"; then continue; fi
    gq '`' <<<"$proofs" || fail "SEC-8 : ligne sans preuve ni mention « $2 » : $line"
    while IFS= read -r proof; do
      case "$proof" in
        apps/api/*::*)
          file="${proof%%::*}"; fn="${proof##*::}"
          [[ "$file" == *.cs ]] || fail "SEC-8 : preuve qui n'est pas un test .NET : $proof"
          gq -E "(void|Task) $fn\(" "$1/$file" || fail "SEC-8 : test introuvable : $proof" ;;
        conformance\ *)
          read -r _ cid cname <<<"$proof"
          gq -E "\"$cname\"|\"${cname#token-}\"" "$1"/infra/conformance/*.go || fail "SEC-8 : cas de conformité introuvable : $proof"
          gq -F "\"$cid\"" "$1"/infra/conformance/*.go || fail "SEC-8 : exigence de conformité introuvable : $proof" ;;
        make\ *)
          gq -E "^${proof#make }:" "$1/apps/api/Makefile" || fail "SEC-8 : cible introuvable : $proof" ;;
        *) fail "SEC-8 : preuve illisible : $proof" ;;
      esac
    done < <(grep -oE '`[^`]+`' <<<"$proofs" | tr -d '`')
  done < <(grep -E '^\| V[0-9]+\.' "$doc")
  local want got
  want="$(tr -s ' \n' '\n\n' <<<"$asvs_l2" | grep . | sort)"
  got="$(grep -E '^\| V[0-9]+\.' "$doc" | cut -d'|' -f2 | grep -oE 'V[0-9]+\.[0-9]+\.[0-9]+' | sort)"
  [[ "$(uniq -d <<<"$got")" == "" ]] || fail "SEC-8 : exigences présentes deux fois : $(uniq -d <<<"$got" | tr '\n' ' ')"
  [[ "$got" == "$want" ]] || fail "SEC-8 : exigences de niveau 2 manquantes ($(comm -23 <(echo "$want") <(echo "$got") | tr '\n' ' ')) ou en trop ($(comm -13 <(echo "$want") <(echo "$got") | tr '\n' ' '))"
  gq -E 'internal/|_test\.go|golang|go\.mod|sqlc' "$doc" && fail "SEC-8 : le référentiel du back .NET cite le socle Go"
  wc -l <<<"$got" | tr -d ' '
}
# Après make remove-example : aucune preuve tirée de l'exemple (ses tests, ou un
# cas de conformité du seul profil complet) ne reste dans le référentiel.
check_baseline_core() { # <projet> <mention>
  local doc="$1/docs/security-baseline.md" full
  check_baseline "$1" "$2" >/dev/null
  gq -F 'Modules/Notes' "$doc" && fail "SEC-8 : après remove-example, le référentiel cite encore les tests de l'exemple"
  full="$(sed -n 's/.*name: "\([^"]*\)", fullOnly: true.*/\1/p' "$1"/infra/conformance/*.go | paste -sd'|' -)"
  [[ -n "$full" ]] || fail "SEC-8 : cas du profil complet introuvables dans la suite"
  gq -E "\`conformance [A-Z0-9-]+ ($full)\`" "$doc" && fail "SEC-8 : après remove-example, le référentiel cite un cas du seul profil complet"
  return 0
}
n_fr="$(check_baseline "$p" 'à la charge du projet')"
render net-en front_tech=none commit_language=en
n_en="$(check_baseline "$tmp/net-en" "project's responsibility")"
[[ "$n_fr" == "$n_en" ]] || fail "SEC-8 : versions française ($n_fr) et anglaise ($n_en) différentes"
gq 'Ajouter une feature' "$api/README.md" && gq 'Adding a feature' "$tmp/net-en/apps/api/README.md" || fail "D12 : README du socle non rendu dans la langue du projet"
[[ "$n_fr" == 259 ]] || fail "SEC-8 : $n_fr exigences au lieu de 259"
ok "SEC-8 : les $n_fr exigences ASVS 4.0.3 de niveau 2, chacune une fois, avec un test .NET, un cas de conformité ou une cible existants, ou « à la charge du projet » et sa raison (FR et EN)"

echo "═══ MNT-3, MOD-1, EXP-1 : README, procédure d'ajout, déploiement, variables ═══"
for section in '## Démarrer' '## Structure' '## Ajouter une feature' '## Variables' '## Déployer' "## Retirer l'exemple"; do
  gq -F "$section" "$api/README.md" || fail "MNT-3 : section « $section » absente du README du socle"
done
steps="$(sed -n '/^## Ajouter une feature/,/^## /p' "$api/README.md" | grep -cE '^[0-9]+\. ')"
lines="$(sed -n '/^## Ajouter une feature/,/^## /p' "$api/README.md" | wc -l | tr -d ' ')"
[[ "$steps" -ge 5 && "$lines" -le 60 ]] || fail "MOD-1 : procédure d'ajout de domaine ($steps étapes, $lines lignes ; une page au plus)"
for var in DATABASE_URL OIDC_ISSUER OIDC_AUDIENCE OIDC_CLIENT_ID PORT PUBLIC_BASE_URL WEB_APP_URL CORS_ALLOWED_ORIGINS METRICS_ENABLED METRICS_ADDR; do
  gq -E "^#? ?$var=" "$p/.env.example" || fail "EXP-1 : $var non documentée dans .env.example"
  gq -F "\`$var\`" "$api/README.md" || fail "EXP-1 : $var absente du tableau des variables du README"
done
gq -iE 'Cloud Run|Fly\.io' "$api/README.md" || fail "EXP-1 : guide de déploiement à l'usage absent"
grep -E '=' "$p/.env.example" | grep -viE 'dev-only-|^#|=$|localhost|127\.0\.0\.1|=app$|=app-api$|=true$|=info$|=[0-9]+$|admin$' \
  && fail "SEC-5 : valeur qui n'est pas de développement dans .env.example"
ok "README : six sections ; ajout de domaine en $steps étapes ($lines lignes) ; dix variables documentées ; guide de déploiement ; .env.example sans valeur réelle"

echo "═══ Compatibilité : socle .NET et référentiel générés une fois ═══"
tplrepo="$tmp/tplrepo"
mkdir -p "$tplrepo" && cp -R "$src/copier.yml" "$src/template" "$tplrepo/"
gitc() { git -C "$tplrepo" -c user.email=t@t -c user.name=t "$@"; }
gitc init -q && gitc add -A && gitc commit -qm v1 && gitc tag v998.0.0
copier copy --defaults --trust --vcs-ref=v998.0.0 --data project_name=upd --data back_tech=dotnet --data front_tech=none \
  --data starter_code=true "$tplrepo" "$tmp/upd" >"$tmp/upd.log" 2>&1 || { show 20 "$tmp/upd.log"; fail "compatibilité : rendu v998 échoué"; }
( cd "$tmp/upd" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -qm init )
printf '\nLigne ajoutée par le projet.\n' >> "$tmp/upd/docs/security-baseline.md"
printf '\n// Changed by the project.\n' >> "$tmp/upd/apps/api/src/Api/Program.cs"
rm "$tmp/upd/apps/api/README.md"
( cd "$tmp/upd" && git add -A && git -c user.email=t@t -c user.name=t commit -qm "projet" )
printf '\n<!-- v999 -->\n' >> "$tplrepo/template/docs/security-baseline.md.jinja"
printf '\n// v999\n' >> "$tplrepo/template/apps/{% if back_tech == 'dotnet' %}api{% endif %}/src/Api/Program.cs"
gitc commit -qam v2 && gitc tag v999.0.0
( cd "$tmp/upd" && copier update --defaults --trust --vcs-ref=v999.0.0 ) >"$tmp/upd2.log" 2>&1 || { show 20 "$tmp/upd2.log"; fail "compatibilité : copier update échoué"; }
gq 'Ligne ajoutée par le projet' "$tmp/upd/docs/security-baseline.md" || fail "compatibilité : docs/security-baseline.md réécrit par copier update"
gq 'v999' "$tmp/upd/docs/security-baseline.md" "$tmp/upd/apps/api/src/Api/Program.cs" && fail "compatibilité : code de départ mis à jour par le gabarit (génération unique, D2)"
gq 'Changed by the project' "$tmp/upd/apps/api/src/Api/Program.cs" || fail "compatibilité : Program.cs modifié par le projet réécrit par copier update"
[[ ! -e "$tmp/upd/apps/api/README.md" ]] || fail "compatibilité : README du socle supprimé puis recréé"
[[ -z "$(cd "$tmp/upd" && find . -name '*.rej')" ]] || fail "compatibilité : .rej produit"
ok "copier update : code et référentiel modifiés intacts, fichier supprimé non recréé, aucun .rej"

if [[ "$live" != 1 ]]; then
  echo "  ⏭️  volet réel sauté (AIC_STARTER_LIVE=1 et Docker : make check, sans .NET, make dev, migrations, remove-example, témoins SEC-5, SEC-6, QLT-2, MOD-1)"
  echo "✅ test-starter-dotnet-api PASS (hors ligne)"
  exit 0
fi

# ─── Volet réel ───
# nonet_path : un PATH sans dotnet (les autres outils de son dossier restent).
nonet_path() {
  local bin="$tmp/nonet-bin" dir out="" f
  mkdir -p "$bin"
  IFS=: read -r -a dirs <<<"$PATH"
  for dir in "${dirs[@]}"; do
    if [[ -x "$dir/dotnet" ]]; then
      for f in "$dir"/*; do
        case "$(basename "$f")" in dotnet) ;; *) [[ -e "$bin/$(basename "$f")" ]] || ln -s "$f" "$bin/" ;; esac
      done
    else
      out="$out:$dir"
    fi
  done
  printf '%s%s' "$bin" "$out"
}
free_port() { python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])'; }
isolate() { # <projet> : ports et projet Compose propres à ce test
  local proj="$1" port; port="$(free_port)"
  sed -e "s/^POSTGRES_PORT=.*/POSTGRES_PORT=$port/" -e "s/localhost:5432/localhost:$port/g" "$proj/.env.example" > "$proj/.env"
  printf 'COMPOSE_PROJECT_NAME=%s\n' "aic-net-$(basename "$proj")-$$" >> "$proj/.env"
  ( cd "$proj" && git init -q && printf '%s\n' '.env' >> .gitignore && git add -A && git -c user.email=t@t -c user.name=t commit -qm init )
}

echo "═══ QLT-1 / CTR-4 : make check sur un rendu neuf ═══"
isolate "$p"
# PRF-1 : le démarrage se compare à la version de base, tour à tour sur cette
# machine. La CI de la matrice fournit PERF_BASELINE_BIN (back publié de la version
# de base) ; sinon une publication de ce même rendu sert de base, pour éprouver le chemin.
if [[ -z "${PERF_BASELINE_BIN:-}" ]]; then
  ( cd "$api" && dotnet publish src/Api -c Release -o "$tmp/api-base" --nologo ) >"$tmp/base-build.log" 2>&1 || { show 20 "$tmp/base-build.log"; fail "PRF-1 : back de base non publié"; }
  export PERF_BASELINE_BIN="$tmp/api-base/Api"
fi
began=$(date +%s)
make -C "$p" check >"$tmp/check.log" 2>&1 || { show 80 "$tmp/check.log"; fail "QLT-1 : make check rouge sur un rendu neuf"; }
gq 'base_ready_s=' "$api/bin/perf-start.txt" || fail "PRF-1 : démarrage non comparé à la version de base"
t_check=$(( $(date +%s) - began ))
for want in 'dotnet format: no file to format' '0 Warning\(s\)' 'ArchitectureTests' 'coverage of Auth and Modules' \
  'build: publish output identical on two builds' 'PRF-3: arch=' 'audit: no vulnerable package' 'VERDICT CTR-4 pass' 'CONFORMANCE_EXEC: ok profile=full' 'PRF-1: '; do
  gq -E "$want" "$tmp/check.log" || fail "QLT-1 : make check n'a pas couvert « $want »"
done
cover="$(grep -oE 'coverage of Auth and Modules: [0-9.]+' "$tmp/check.log" | grep -oE '[0-9.]+$')"
perf_image="$(cat "$api/bin/perf-image.txt")"; perf_start="$(tr '\n' ' ' < "$api/bin/perf-start.txt")"
ok "make check vert en ${t_check}s : format, analyseurs, architecture, tests sur PostgreSQL (couverture $cover %), publication reproductible, image, audit, conformité full"
echo "  PRF-1 : $perf_start ; PRF-3 : $perf_image"

echo "═══ PRF-3 : mémoire au repos comparée à l'image de la version de base ═══"
# La CI construit l'image de la version de base sur sa machine (PERF_BASELINE_IMAGE) :
# ici, l'image de make check sert de base, et la version courante retient 40 Mo de plus.
pimage="$(basename "$p" | tr 'A-Z' 'a-z')-api"
docker tag "$pimage:local" "$pimage:perf-base"
cp "$api/src/Api/Program.cs" "$tmp/Program.cs.main"
perl -0pi -e 's#(    public static async Task ServeAsync\(WebApplication app\)\n    \{\n)#$1        var ballast = new byte[40_000_000]; System.Array.Fill(ballast, (byte)1); GC.KeepAlive(ballast); // witness: heavier at rest\n        app.Lifetime.ApplicationStopping.Register(() => GC.KeepAlive(ballast));\n#' "$api/src/Api/Program.cs"
gq -F 'witness: heavier at rest' "$api/src/Api/Program.cs" || fail "témoin PRF-3 : surcharge mémoire non posée"
PERF_ENFORCE=1 PERF_BASELINE_IMAGE="$pimage:perf-base" make -C "$api" build >"$tmp/mem-witness.log" 2>&1 \
  && fail "témoin PRF-3 : une version qui retient 40 Mo de plus au repos reste verte face à l'image de base"
gq -F 'idle memory of the container against the base version' "$tmp/mem-witness.log" && gq -F 'above the reference' "$tmp/mem-witness.log" \
  || { show 30 "$tmp/mem-witness.log"; fail "témoin PRF-3 : échec sans la comparaison à l'image de base"; }
gq 'base_idle_memory_bytes=' "$api/bin/perf-image.txt" || fail "PRF-3 : mémoire de l'image de base non relevée"
cp "$tmp/Program.cs.main" "$api/src/Api/Program.cs"
docker tag "$pimage:perf-base" "$pimage:local" && docker image rm "$pimage:perf-base" >/dev/null
ok "PRF-3 : mémoire au repos comparée à l'image de la version de base lancée sur la même machine ; témoin +40 Mo rouge"

echo "═══ Principe 5 : make check sans .NET sur le poste ═══"
nonet="$(nonet_path)"
PATH="$nonet" command -v dotnet >/dev/null && fail "principe 5 : le PATH de l'essai contient encore dotnet"
render net-nonet front_tech=none
isolate "$tmp/net-nonet"
# PRF-1 dans le conteneur : le back de base (publication Linux de la plateforme du
# conteneur) est monté par le Makefile ; la comparaison doit avoir lieu là aussi.
docker_arch="$(docker version -f '{{.Server.Arch}}')"
rid="linux-$( [[ "$docker_arch" == amd64 ]] && echo x64 || echo arm64)"
# Publiée depuis une copie : une publication pour un runtime écrit ce runtime dans
# packages.lock.json, que la restauration verrouillée de make lint refuserait.
cp -R "$tmp/net-nonet/apps/api" "$tmp/base-src"
( cd "$tmp/base-src" && dotnet publish src/Api -c Release -r "$rid" --self-contained false -o "$tmp/api-base-linux" --nologo ) >"$tmp/base-linux.log" 2>&1 \
  || { show 20 "$tmp/base-linux.log"; fail "PRF-1 : back de base Linux non publié"; }
PATH="$nonet" PERF_BASELINE_BIN="$tmp/api-base-linux/Api" make -C "$tmp/net-nonet" check >"$tmp/check-nonet.log" 2>&1 || { show 60 "$tmp/check-nonet.log"; fail "principe 5 : make check rouge sans .NET sur le poste"; }
gq 'base_ready_s=' "$tmp/net-nonet/apps/api/bin/perf-start.txt" || fail "PRF-1 : sans .NET, le démarrage n'est pas comparé à la version de base dans le conteneur"
for want in 'no local .NET SDK, make lint in the toolchain container' 'no local .NET SDK, make test in the toolchain container' \
  'coverage of Auth and Modules' 'PRF-3: arch=' 'CONFORMANCE_EXEC: ok profile=full'; do
  gq -F "$want" "$tmp/check-nonet.log" || fail "principe 5 : make check sans .NET n'a pas couvert « $want »"
done
# Témoin PRF-1 : la version courante démarre 1 s plus tard que la base ; avec
# PERF_ENFORCE=1 (comme CI=true), make conformance échoue, dans le conteneur.
program="$tmp/net-nonet/apps/api/src/Api/Program.cs"
cp "$program" "$tmp/Program.cs.keep"
perl -0pi -e 's#(    public static async Task ServeAsync\(WebApplication app\)\n    \{\n)#$1        await Task.Delay(1000).ConfigureAwait(false); // witness: a slower start\n#' "$program"
gq -F 'witness: a slower start' "$program" || fail "témoin PRF-1 : ralentissement non posé"
PATH="$nonet" PERF_ENFORCE=1 PERF_BASELINE_BIN="$tmp/api-base-linux/Api" make -C "$tmp/net-nonet/apps/api" conformance >"$tmp/perf-witness.log" 2>&1 \
  && fail "témoin PRF-1 : un démarrage 1 s plus lent que la base reste vert"
gq -F 'against the base version' "$tmp/perf-witness.log" && gq -F 'above the reference' "$tmp/perf-witness.log" \
  || { show 30 "$tmp/perf-witness.log"; fail "témoin PRF-1 : échec sans la comparaison à la version de base"; }
cp "$tmp/Program.cs.keep" "$program"
ok "PRF-1 dans le conteneur : démarrage comparé au back de base ; témoin 1 s plus lent rouge avec PERF_ENFORCE=1"
ok "make check vert sans .NET sur le poste : chaque cible du back dans l'image d'outils, base et image par le réseau Compose"

echo "═══ make dev : connexion réelle par Keycloak, de bout en bout (sans .NET sur le poste) ═══"
# Le royaume de développement n'accepte que http://localhost:8000/auth/callback :
# le back de make dev écoute donc sur 8000 ; le fournisseur sur un port libre.
if (exec 3<>/dev/tcp/127.0.0.1/8000) 2>/dev/null; then fail "make dev : le port 8000 est occupé sur ce poste"; fi
idp_port="$(free_port)"
sed -i.bak -e "s/^IDP_PORT=.*/IDP_PORT=$idp_port/" -e "s#localhost:8080#localhost:$idp_port#g" "$p/.env" && rm -f "$p/.env.bak"
# SESSION_IDLE_TTL=1m : max_age de 60 s, éprouvé ci-dessous contre Keycloak (V3.3.2).
( cd "$p" && PATH="$nonet" SESSION_IDLE_TTL=1m exec make dev ) >"$tmp/make-dev.log" 2>&1 &
dev_pid=$!
ready=0
for _ in $(seq 1 300); do
  if curl -fsS -o /dev/null http://localhost:8000/readyz 2>/dev/null; then ready=1; break; fi
  kill -0 "$dev_pid" 2>/dev/null || break
  sleep 1
done
[[ "$ready" -eq 1 ]] || { show 40 "$tmp/make-dev.log"; fail "make dev : le back n'est pas prêt (PostgreSQL, Keycloak, migrations, API)"; }
api_url=http://localhost:8000
kc_jar="$tmp/kc.jar"
cookie_of() { sed -n "s/^[Ss]et-[Cc]ookie: $1=\([^;]*\).*/\1/p" "$2" | tail -1 | tr -d '\r'; }
curl -sS -D "$tmp/login.h" -o /dev/null "$api_url/auth/login"
authz="$(sed -n 's/^[Ll]ocation: //p' "$tmp/login.h" | tr -d '\r')"
login_cookie="$(cookie_of __Host-login "$tmp/login.h")"
[[ "$authz" == "http://localhost:$idp_port/realms/app/protocol/openid-connect/auth?"* && -n "$login_cookie" ]] \
  || fail "make dev : /auth/login ne redirige pas vers Keycloak ($authz)"
page="$(curl -fsS -c "$kc_jar" -b "$kc_jar" "$authz")" || fail "make dev : page de connexion de Keycloak injoignable"
action="$(grep -o 'action="[^"]*"' <<<"$page" | sed -n 1p | sed 's/^action="//; s/"$//; s/&amp;/\&/g')"
callback="$(curl -sS -c "$kc_jar" -b "$kc_jar" -o /dev/null -w '%{redirect_url}' --data-urlencode username=alice \
  --data-urlencode "password=dev-only-alice" "$action")"
[[ "$callback" == "$api_url/auth/callback?"* ]] || fail "make dev : Keycloak ne renvoie pas vers le back ($callback)"
curl -sS -D "$tmp/callback.h" -o "$tmp/callback.b" -H "Cookie: __Host-login=$login_cookie" "$callback"
session="$(cookie_of __Host-session "$tmp/callback.h")"
head -1 "$tmp/callback.h" | gq ' 302' && [[ -n "$session" ]] || { cat "$tmp/callback.h" "$tmp/callback.b"; fail "make dev : le retour de Keycloak n'ouvre pas de session"; }
info="$(curl -fsS -H "Cookie: __Host-session=$session" "$api_url/auth/session")"
csrf="$(jq -r '.csrfToken // empty' <<<"$info")"
[[ "$(jq -r .authenticated <<<"$info")" == true && -n "$csrf" && "$(jq -r .user.issuer <<<"$info")" == "http://localhost:$idp_port/realms/app" ]] \
  || fail "make dev : session non ouverte par Keycloak : $info"
created="$(curl -fsS -H "Cookie: __Host-session=$session" -H "X-CSRF-Token: $csrf" -H 'Content-Type: application/json' \
  -d '{"title":"première note","body":"créée par la session web"}' "$api_url/v1/notes")" || fail "make dev : création d'une note par la session web refusée"
[[ "$(jq -r .title <<<"$created")" == "première note" ]] || fail "make dev : note créée inattendue : $created"
[[ "$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H "Cookie: __Host-session=$session" -H "X-CSRF-Token: $csrf" "$api_url/auth/logout")" == 204 ]] \
  || fail "make dev : déconnexion refusée"
[[ "$(curl -fsS -H "Cookie: __Host-session=$session" "$api_url/auth/session" | jq -r .authenticated)" == false ]] || fail "make dev : session encore ouverte après la déconnexion"
# V3.3.2 : une session Keycloak encore ouverte reconnecte sans formulaire tant
# que l'authentification a moins de max_age (60 s ici) ; au-delà, Keycloak
# redemande le mot de passe.
login_location() { curl -sS -D "$tmp/login-again.h" -o /dev/null "$api_url/auth/login"; sed -n 's/^[Ll]ocation: //p' "$tmp/login-again.h" | tr -d '\r'; }
kc2="$tmp/kc2.jar"
loc="$(login_location)"
[[ "$loc" == *"max_age=60"* ]] || fail "make dev : la demande d'autorisation ne porte pas max_age=60 ($loc)"
page="$(curl -fsS -c "$kc2" -b "$kc2" "$loc")" || fail "make dev : page de connexion de Keycloak injoignable"
action="$(grep -o 'action="[^"]*"' <<<"$page" | sed -n 1p | sed 's/^action="//; s/"$//; s/&amp;/\&/g')"
[[ "$(curl -sS -c "$kc2" -b "$kc2" -o /dev/null -w '%{redirect_url}' --data-urlencode username=alice \
  --data-urlencode "password=dev-only-alice" "$action")" == "$api_url/auth/callback?"* ]] || fail "make dev : seconde connexion d'alice refusée par Keycloak"
[[ "$(curl -sS -c "$kc2" -b "$kc2" -o /dev/null -w '%{redirect_url}' "$(login_location)")" == "$api_url/auth/callback?"* ]] \
  || fail "make dev : sous max_age, la session Keycloak ouverte ne reconnecte pas sans formulaire"
sleep 62
code="$(curl -sS -c "$kc2" -b "$kc2" -o "$tmp/kc-again.html" -w '%{http_code}' "$(login_location)")"
[[ "$code" == 200 ]] && gq 'name="password"' "$tmp/kc-again.html" \
  || fail "make dev : au-delà de max_age, Keycloak reconnecte sans redemander le mot de passe ($code)"
ok "V3.3.2 contre Keycloak : sous max_age (SESSION_IDLE_TTL) la session du fournisseur reconnecte, au-delà le mot de passe est redemandé"
docker stop -t 10 "$(basename "$p")-api-toolchain-dev" >/dev/null 2>&1 || fail "make dev : conteneur du back introuvable"
wait "$dev_pid" 2>/dev/null || true
foreign="$(find "$p/apps/api" ! -user "$(id -un)" | sed -n 1p)"
[[ -z "$foreign" ]] || fail "make dev en conteneur : l'arrêt laisse des fichiers qui n'appartiennent pas à l'utilisateur ($foreign)"
gq -F 'no local .NET SDK, make dev in the toolchain container' "$tmp/make-dev.log" || fail "make dev : l'image d'outils n'a pas été employée"
ok "make dev sans .NET sur le poste : PostgreSQL, Keycloak, migrations et API ; connexion d'alice par le formulaire de Keycloak (PKCE), session HttpOnly, note créée avec le jeton CSRF, déconnexion révoquée"

echo "═══ make dev sans .NET : l'environnement l'emporte sur le fichier, comme sur le poste ═══"
cp "$p/.env" "$tmp/env.keep"
sed -i.bak -e "s/^PORT=.*/PORT=8000/" -e "s#^OIDC_ISSUER=.*#OIDC_ISSUER=http://localhost:1/realms/absent#" \
  -e "s/^IDP_PORT=.*/IDP_PORT=1/" "$p/.env" && rm -f "$p/.env.bak"
eport="$(free_port)"
( cd "$p/apps/api" && PATH="$nonet" exec env PORT="$eport" IDP_PORT="$idp_port" OIDC_ISSUER="http://localhost:$idp_port/realms/app" \
    PUBLIC_BASE_URL="http://localhost:$eport" make dev ) >"$tmp/make-dev-env.log" 2>&1 &
dev_pid=$!
ready=0
for _ in $(seq 1 300); do
  if curl -fsS -o /dev/null "http://localhost:$eport/readyz" 2>/dev/null; then ready=1; break; fi
  kill -0 "$dev_pid" 2>/dev/null || break
  sleep 1
done
[[ "$ready" -eq 1 ]] || { show 40 "$tmp/make-dev-env.log"; fail "make dev sans .NET : le back n'écoute pas sur le port fourni par l'environnement ($eport)"; }
if (exec 3<>/dev/tcp/127.0.0.1/8000) 2>/dev/null; then fail "make dev sans .NET : le port du fichier (8000) est publié malgré l'environnement"; fi
curl -sS -D "$tmp/login-env.h" -o /dev/null "http://localhost:$eport/auth/login"
authz="$(sed -n 's/^[Ll]ocation: //p' "$tmp/login-env.h" | tr -d '\r')"
[[ "$authz" == "http://localhost:$idp_port/realms/app/protocol/openid-connect/auth?"* && "$authz" == *"redirect_uri=http%3A%2F%2Flocalhost%3A$eport%2Fauth%2Fcallback"* ]] \
  || { cat "$tmp/login-env.h"; fail "make dev sans .NET : l'émetteur ou l'adresse publique de l'environnement ne sont pas appliqués ($authz)"; }
docker stop -t 10 "$(basename "$p")-api-toolchain-dev" >/dev/null 2>&1 || fail "make dev sans .NET : conteneur du back introuvable"
wait "$dev_pid" 2>/dev/null || true
foreign="$(find "$p/apps/api" ! -user "$(id -un)" | sed -n 1p)"
[[ -z "$foreign" ]] || fail "make dev en conteneur : l'arrêt laisse des fichiers qui n'appartiennent pas à l'utilisateur ($foreign)"
cp "$tmp/env.keep" "$p/.env"
ok "make dev sans .NET : port, émetteur, port du fournisseur et adresse publique pris dans l'environnement avant le fichier"

echo "═══ CTR-4 : suite de conformité (run) contre le back démarré par make dev ═══"
conf="$(ls "$p"/infra/conformance/bin/conformance* 2>/dev/null | grep -v linux | sed -n 1p)"
[[ -n "$conf" && -x "$conf" ]] || fail "CTR-4 : suite non construite pour ce poste par make check"
"$conf" issuer --addr 127.0.0.1:0 --url-file "$tmp/issuer.url" >"$tmp/issuer.log" 2>&1 &
issuer_pid=$!
for _ in $(seq 1 50); do [[ -s "$tmp/issuer.url" ]] && break; sleep 0.1; done
iss="$(cat "$tmp/issuer.url")/a"
dport="$(free_port)"; mport="$(free_port)"
( cd "$p" && exec env OIDC_ISSUER="$iss" OIDC_AUDIENCE=app-api OIDC_CLIENT_ID=app OIDC_JWKS_URL="$iss/jwks" PORT="$dport" \
    PUBLIC_BASE_URL="http://127.0.0.1:$dport" METRICS_ENABLED=true METRICS_ADDR="127.0.0.1:$mport" ROUTES_FILE="$tmp/dev-routes.jsonl" \
    make -s --no-print-directory -C apps/api dev LOCAL_DB=0 ) >"$tmp/dev-api.log" 2>"$tmp/dev-api.err" &
dev_pid=$!
for _ in $(seq 1 240); do curl -fsS -o /dev/null "http://127.0.0.1:$dport/readyz" 2>/dev/null && break; sleep 0.5; done
CONFORMANCE_BASE_URL="http://127.0.0.1:$dport" CONFORMANCE_ISSUER_URL="$iss" CONFORMANCE_LOG_FILE="$tmp/dev-api.log" \
  CONFORMANCE_ROUTES_FILE="$tmp/dev-routes.jsonl" CONFORMANCE_METRICS_URL="http://127.0.0.1:$mport/metrics" \
  "$conf" run --openapi "$api/openapi.yaml" >"$tmp/run.log" 2>&1 || { grep -E '^(FAIL|VERDICT)' "$tmp/run.log" | sed -n '1,30p'; show 20 "$tmp/dev-api.err"; fail "CTR-4 : suite de conformité rouge contre le back de make dev"; }
api_pid="$(lsof -nP -iTCP:"$dport" -sTCP:LISTEN -t | sed -n 1p)"
[[ -n "$api_pid" ]] && kill -TERM "$api_pid"
wait "$dev_pid" 2>/dev/null || true
kill "$issuer_pid" 2>/dev/null || true
gq '^CONFORMANCE: ok profile=full' "$tmp/run.log" || fail "CTR-4 : verdict de la suite absent"
ok "suite de conformité (run, profil full) verte contre le back démarré par make dev : $(grep -c '^PASS' "$tmp/run.log") cas"

echo "═══ DAT-1 : make migrate sur base vide, deux fois ═══"
make -s -C "$p" infra-db >/dev/null 2>&1
dc="docker compose -p $(make -s -C "$p" compose-project) --env-file $p/.env -f $p/infra/compose.yaml"
$dc exec -T postgres psql -U app -d app -qc 'DROP SCHEMA public CASCADE; CREATE SCHEMA public;' >/dev/null
make -C "$p" migrate >"$tmp/migrate1.log" 2>&1 || { cat "$tmp/migrate1.log"; fail "DAT-1 : make migrate rouge sur base vide"; }
make -C "$p" migrate >"$tmp/migrate2.log" 2>&1 || { cat "$tmp/migrate2.log"; fail "DAT-1 : second make migrate rouge"; }
gq '"count":3' "$tmp/migrate1.log" && gq '"count":0' "$tmp/migrate2.log" || { cat "$tmp/migrate1.log" "$tmp/migrate2.log"; fail "DAT-1 : trois migrations puis aucune attendues"; }
ok "make migrate : 3 versions sur base vide, puis 0 (rejouable), étape séparée du démarrage"

echo "═══ EXP-1 : la commande migrate du README, telle quelle, sur l'image de production ═══"
$dc exec -T postgres psql -U app -d app -qc 'DROP SCHEMA public CASCADE; CREATE SCHEMA public;' >/dev/null
image="$(basename "$p" | tr 'A-Z' 'a-z')-api:local"
gq -F 'docker run --rm -e DATABASE_URL=… <registre>/api:<version> migrate' "$api/README.md" || fail "EXP-1 : commande migrate du README changée"
docker run --rm --network "$(make -s -C "$p" compose-project)_default" \
  -e DATABASE_URL='postgres://app:dev-only-postgres@postgres:5432/app?sslmode=disable' "$image" migrate >"$tmp/migrate-image.log" 2>&1 \
  || { cat "$tmp/migrate-image.log"; fail "EXP-1 : la commande migrate du README échoue avec DATABASE_URL seule"; }
gq '"count":3' "$tmp/migrate-image.log" || { cat "$tmp/migrate-image.log"; fail "EXP-1 : migrations non appliquées par l'image"; }
ok "commande migrate du README : l'image applique les 3 migrations sur base vide avec DATABASE_URL seule"

echo "═══ Témoins : QLT-2 (seuil de couverture), SEC-6 (vulnérabilité), SEC-5 (secret) ═══"
make -C "$api" test COVER_MIN=101 >"$tmp/cover-witness.log" 2>&1 && fail "QLT-2 : un seuil de couverture inatteignable ne fait pas échouer make test"
gq 'minimum 101' "$tmp/cover-witness.log" || { show 20 "$tmp/cover-witness.log"; fail "QLT-2 : échec sans le contrôle du seuil"; }
for f in Directory.Packages.props src/Api/Api.csproj src/Api/packages.lock.json; do cp "$api/$f" "$tmp/$(basename "$f").bak"; done
perl -0pi -e 's#(  </ItemGroup>\n</Project>)#    <PackageVersion Include="Newtonsoft.Json" Version="12.0.1" />\n$1#' "$api/Directory.Packages.props"
perl -0pi -e 's#(<PackageReference Include="Dapper" />)#$1\n    <PackageReference Include="Newtonsoft.Json" />#' "$api/src/Api/Api.csproj"
gq -F 'Newtonsoft.Json' "$api/src/Api/Api.csproj" "$api/Directory.Packages.props" || fail "SEC-6 : témoin non posé"
make -C "$api" audit >"$tmp/audit-witness.log" 2>&1 && fail "SEC-6 : make audit vert malgré une dépendance vulnérable"
gq -E 'GHSA-[0-9a-z]{4}-[0-9a-z]{4}-[0-9a-z]{4}' "$tmp/audit-witness.log" || { show 20 "$tmp/audit-witness.log"; fail "SEC-6 : échec de make audit sans identifiant de vulnérabilité"; }
cp "$tmp/Directory.Packages.props.bak" "$api/Directory.Packages.props"; cp "$tmp/Api.csproj.bak" "$api/src/Api/Api.csproj"; cp "$tmp/packages.lock.json.bak" "$api/src/Api/packages.lock.json"
make -s -C "$api" audit >/dev/null 2>&1 || fail "SEC-6 : make audit rouge après retrait du témoin"
# Ce que la CI analyse : le contenu versionné du projet (une extraction neuve),
# sans les sorties ignorées de make (bin/, obj/, caches de paquets).
scan_versioned() { # <journal>
  local dir="$tmp/scan.$RANDOM"
  mkdir -p "$dir" && git -C "$p" archive HEAD | tar -x -C "$dir"
  docker run --rm -v "$dir:/repo:ro" zricethezav/gitleaks:v8.30.1 dir /repo --no-banner --redact >"$1" 2>&1
}
( cd "$p" && git add -A && git -c user.email=t@t -c user.name=t commit -qm "after make check" --allow-empty )
scan_versioned "$tmp/gitleaks.log" || { cat "$tmp/gitleaks.log"; fail "SEC-5 : gitleaks signale un secret dans le rendu"; }
printf 'aws_key_id = "%s%s"\n' AKIA Q7TZ3WXK5MPL2RYD > "$api/src/Api/leak.txt"
( cd "$p" && git add -A && git -c user.email=t@t -c user.name=t commit -qm leak )
scan_versioned "$tmp/gitleaks2.log" && fail "SEC-5 : secret planté non détecté"
( cd "$p" && git reset -q --hard HEAD~1 )
ok "seuil de couverture imposé (témoin 101 % rouge) ; audit rouge sur Newtonsoft.Json 12.0.1 puis vert ; gitleaks vert sur le rendu, secret planté détecté"

echo "═══ MOD-1 : procédure d'ajout de domaine du README, exécutée, puis retrait de l'exemple ═══"
# Le module Todos (Task serait ambigu avec System.Threading.Tasks.Task) suit le README sur ce rendu même : copie du module d'exemple,
# migration, contrat avec ses propres schémas, branchements hors des blocs
# example:begin/end ; make remove-example et make check tournent ensuite sur le
# projet enrichi (principe 6).
mapi="$api"
cp -R "$mapi/src/Api/Modules/Notes" "$mapi/src/Api/Modules/Todos"
cp -R "$mapi/tests/Api.Tests/Modules/Notes" "$mapi/tests/Api.Tests/Modules/Todos"
while IFS= read -r f; do
  perl -pi -e 's/Notes/Todos/g; s/Note/Todo/g; s/notes/todos/g; s/\bnote\b/todo/g' "$f"
done < <(find "$mapi/src/Api/Modules/Todos" "$mapi/tests/Api.Tests/Modules/Todos" -name '*.cs')
while IFS= read -r f; do mv "$f" "${f//Note/Todo}"; done < <(find "$mapi/src/Api/Modules/Todos" "$mapi/tests/Api.Tests/Modules/Todos" -name '*Note*')
perl -pe 's/notes/todos/g' "$mapi/src/Api/Migrations/0003_notes.sql" > "$mapi/src/Api/Migrations/0004_todos.sql"
perl -0pi -e 's#(// example:end \(services\)\n)#$1        services.AddScoped<Api.Modules.Todos.Applications.Ports.ITodoStore, Api.Modules.Todos.Infrastructures.PostgresTodoStore>();\n        Api.Modules.Todos.Applications.Presentation.TodosEndpoints.AddUseCases(services);\n#; s#(// example:end \(routes\)\n)#$1        Api.Modules.Todos.Applications.Presentation.TodosEndpoints.Map(routes);\n#' "$mapi/src/Api/Program.cs"
yq -i '.paths["/v1/todos"] = .paths["/v1/notes"] | .paths["/v1/todos/{id}"] = .paths["/v1/notes/{id}"]
  | .components.schemas.Todo = .components.schemas.Note | .components.schemas.TodoPage = .components.schemas.NotePage
  | .components.schemas.TodoCreate = .components.schemas.NoteCreate | .components.schemas.TodoUpdate = .components.schemas.NoteUpdate
  | .components.parameters.TodoId = .components.parameters.NoteId
  | (.paths["/v1/todos"], .paths["/v1/todos/{id}"], .components.schemas.Todo, .components.schemas.TodoPage, .components.schemas.TodoCreate, .components.schemas.TodoUpdate)
      |= (.. |= (select(tag == "!!str") |= (sub("#/components/schemas/Note", "#/components/schemas/Todo") | sub("#/components/parameters/NoteId", "#/components/parameters/TodoId"))))
  | .paths["/v1/todos"].get.operationId = "listTodos" | .paths["/v1/todos"].post.operationId = "createTodo"
  | .paths["/v1/todos/{id}"].get.operationId = "getTodo" | .paths["/v1/todos/{id}"].patch.operationId = "updateTodo"
  | .paths["/v1/todos/{id}"].delete.operationId = "deleteTodo"
  | .paths["/v1/todos"].get.tags = ["todos"] | .paths["/v1/todos"].post.tags = ["todos"]
  | .paths["/v1/todos/{id}"].get.tags = ["todos"] | .paths["/v1/todos/{id}"].patch.tags = ["todos"] | .paths["/v1/todos/{id}"].delete.tags = ["todos"]
  | .tags += [(.tags[] | select(.name == "notes") | .name = "todos")]' "$mapi/openapi.yaml"
[[ "$(yq '[.paths["/v1/todos"], .paths["/v1/todos/{id}"]] | .. | select(tag == "!!str") | select(test("#/components/(schemas|parameters)/Note"))' "$mapi/openapi.yaml")" == "" ]] \
  || fail "MOD-1 : le contrat du module Todos renvoie encore aux schémas des notes"
make -C "$p" contract >"$tmp/mod-contract.log" 2>&1 || { show 20 "$tmp/mod-contract.log"; fail "MOD-1 : le contrat étendu échoue au linter (étape 1 du README)"; }
( cd "$mapi" && dotnet format Api.slnx ) >"$tmp/mod.log" 2>&1 || { show 20 "$tmp/mod.log"; fail "MOD-1 : dotnet format du nouveau module en échec"; }
make -C "$mapi" lint >>"$tmp/mod.log" 2>&1 || { show 40 "$tmp/mod.log"; fail "MOD-1 : make lint rouge après l'ajout du module"; }
( cd "$mapi" && TEST_DATABASE_URL="$(sed -n 's/^TEST_DATABASE_URL=//p' "$p/.env")" REQUIRE_DB=1 dotnet test --project tests/Api.Tests -c Release --nologo --filter 'FullyQualifiedName~Modules.Todos|FullyQualifiedName~Application' ) >>"$tmp/mod.log" 2>&1 \
  || { show 40 "$tmp/mod.log"; fail "MOD-1 : tests rouges après l'ajout du module"; }
ok "module Todos ajouté en suivant le README (copie, migration, câblage, contrat à schémas propres) : make lint et tests verts"

echo "═══ remove-example : back seul, sur le projet enrichi du module Todos ═══"
make -C "$p" remove-example >"$tmp/remove.log" 2>&1 || { cat "$tmp/remove.log"; fail "remove-example en échec (back seul)"; }
[[ ! -e "$api/src/Api/Modules/Notes" && ! -e "$api/tests/Api.Tests/Modules/Notes" && ! -e "$api/src/Api/Migrations/0003_notes.sql" && ! -e "$p/packages/api-client" ]] \
  || fail "remove-example : notes encore présent, ou client créé sur un back seul"
gq -E 'Notes' "$api/src/Api/Program.cs" && fail "remove-example : notes encore câblé"
[[ "$(yq '.paths | has("/v1/notes")' "$api/openapi.yaml")" == false ]] || fail "remove-example : /v1/notes encore dans le contrat"
gq -F 'TodosEndpoints.Map(routes)' "$api/src/Api/Program.cs" && gq -F 'PostgresTodoStore' "$api/src/Api/Program.cs" \
  || fail "remove-example : le module ajouté par le README a perdu son branchement"
[[ "$(yq '.paths | has("/v1/todos")' "$api/openapi.yaml")" == true && "$(yq '(.components.parameters | has("Cursor")) and (.components.parameters | has("Limit"))' "$api/openapi.yaml")" == true ]] \
  || fail "remove-example : le contrat du module Todos a perdu ses routes ou sa pagination"
[[ "$(make -s -C "$p" conformance-profile)" == core ]] || fail "remove-example : profil déduit ≠ core"
make -C "$p" check >"$tmp/check-core.log" 2>&1 || { show 60 "$tmp/check-core.log"; fail "remove-example : make check rouge après le retrait"; }
gq 'CONFORMANCE_EXEC: ok profile=core' "$tmp/check-core.log" || fail "remove-example : conformité pas en profil core"
CONFORMANCE_PROFILE=full make -C "$p" conformance >"$tmp/check-full.log" 2>&1 && fail "témoin : CONFORMANCE_PROFILE=full reste vert après le retrait des notes"
check_baseline_core "$p" 'à la charge du projet'
ok "back seul enrichi de Todos : notes retiré (code, tests, migration, câblage, contrat), Todos toujours branché, aucun client créé, make check vert en profil core, témoin full rouge, référentiel sans preuve de l'exemple"

echo "═══ remove-example : paire avec un front ═══"
render net-pair front_tech=react
pair="$tmp/net-pair"
isolate "$pair"
gq -F '/v1/notes' "$pair/packages/api-client/openapi.yaml" || fail "paire : client initial sans les notes"
make -C "$pair" remove-example >"$tmp/remove-pair.log" 2>&1 || { cat "$tmp/remove-pair.log"; fail "remove-example en échec (paire)"; }
gq -F '/v1/notes' "$pair/packages/api-client/openapi.yaml" && fail "paire : client non régénéré (opérations notes restantes)"
make -C "$pair" check >"$tmp/check-pair.log" 2>&1 || { show 60 "$tmp/check-pair.log"; fail "paire : make check rouge après remove-example"; }
gq 'CONFORMANCE_EXEC: ok profile=core' "$tmp/check-pair.log" || fail "paire : conformité pas en profil core"
check_baseline_core "$pair" 'à la charge du projet'
ok "paire dotnet × react : client régénéré sans notes, make check vert en profil core, référentiel sans preuve de l'exemple"

echo "═══ Propreté : aucun conteneur du test ne reste hors des services Compose ═══"
left="$(docker ps -a --format '{{.Names}}' | grep -E '^api-image-test-|^net-(alone|nonet|pair)-api-toolchain' || true)"
[[ -z "$left" ]] || fail "conteneurs laissés par le test : $left"
ok "aucun conteneur d'image testée ni d'image d'outils restant ; les services Compose sont retirés à la sortie"

echo "✅ test-starter-dotnet-api PASS (volet réel compris)"
