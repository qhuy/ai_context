#!/bin/bash
# test-starter-expo-app.sh — core/starter-expo-app (lot 4 du cahier « socles
# techniques ») : le socle front Expo rendu par `copier copy` (front_tech=expo,
# starter_code=true), exigence par exigence.
#
# Volet hors ligne (copier, jq, yq, git, node) : pile et versions figées,
#   react-native-reusables imposé, contenu minimal, ARC-1, AUT-8 (royaume et
#   application), REU-1, SEC-8 (chaque preuve existe, FR et EN), MOD-1, MNT-2,
#   MNT-3, EXP-2, génération unique (D2).
# Volet réel (AIC_STARTER_LIVE=1, Docker, Node local, Chromium de Playwright) :
#   make check sur une paire Go × Expo neuve (QLT-1), REU-2, témoins (ARC-2, ARC-3,
#   PRF-4, UX-1, SEC-5, SEC-6, QLT-2, MNT-1), make dev, scénarios web et natif
#   contre le back Go et Keycloak (CTR-5, AUT-5, AUT-6, UX-2), MOD-1 exécutée,
#   retrait de l'exemple sur la paire.
# AIC_STARTER_REQUIRE_TOOLS=1 (CI) : un prérequis absent fait échouer le test.
# registre: modules=code-de-depart,rendu-et-regles,cadre-agents audit=live
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "✗ $1" >&2; exit 1; }
ok() { echo "  ✓ $1"; }
gq() { grep "$@" >/dev/null; }
require="${AIC_STARTER_REQUIRE_TOOLS:-0}"
live="${AIC_STARTER_LIVE:-0}"
for bin in copier make jq yq git node; do
  command -v "$bin" >/dev/null 2>&1 && continue
  [[ "$require" == 1 ]] && fail "prérequis absent : $bin (AIC_STARTER_REQUIRE_TOOLS=1)"
  echo "⏭️  test-starter-expo-app SKIP ($bin absent)"; exit 0
done
if [[ "$live" == 1 ]]; then docker info >/dev/null 2>&1 || fail "AIC_STARTER_LIVE=1 demande Docker"; fi

unset DATABASE_URL TEST_DATABASE_URL COMPOSE_PROJECT_NAME POSTGRES_PORT
# Les commits de ce test ne lancent pas la maintenance automatique de git : elle
# recompacte les objets pendant que copier clone le dépôt (échec « failed to copy file »).
export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=maintenance.auto GIT_CONFIG_VALUE_0=false GIT_CONFIG_KEY_1=gc.auto GIT_CONFIG_VALUE_1=0
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-starter-expo.XXXXXX")"
tmp="$(cd "$tmp" && pwd -P)"
pids=(); live_projects=()
volume_prefix() { printf '%s-%s' "$(basename "$1" | tr 'A-Z' 'a-z')" "$(printf '%s' "$1" | cksum | cut -d' ' -f1)"; }
# Arrête le serveur qui écoute sur un port, seulement s'il tourne dans le dossier du test.
stop_port() {
  local pid cwd
  for pid in $(lsof -nP -tiTCP:"$1" -sTCP:LISTEN 2>/dev/null || true); do
    cwd="$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | sed -n 1p)"
    case "$cwd" in "$tmp"/*) kill "$pid" 2>/dev/null || true ;; esac
  done
}
cleanup() {
  local p v c
  stop_port 8000; stop_port 3000
  for p in ${pids[@]+"${pids[@]}"}; do pkill -TERM -P "$p" 2>/dev/null || true; kill "$p" 2>/dev/null || true; done
  for p in ${live_projects[@]+"${live_projects[@]}"}; do
    c="$(docker ps -q --filter "volume=$(volume_prefix "$p")-mobile-node-modules" 2>/dev/null || true)"
    [[ -z "$c" ]] || docker rm -f $c >/dev/null 2>&1 || true
    docker compose -p "$(make -s -C "$p" compose-project 2>/dev/null)" --env-file "$p/.env" -f "$p/infra/compose.yaml" down -v >/dev/null 2>&1 || true
    for v in mobile-node-modules api-client-node-modules npm-cache; do docker volume rm "$(volume_prefix "$p")-$v" >/dev/null 2>&1 || true; done
    docker image rm -f "$(basename "$p")-api:local" >/dev/null 2>&1 || true
  done
  chmod -R u+w "$tmp" 2>/dev/null || true
  rm -rf "$tmp"
}
trap cleanup EXIT

src="$tmp/src"; mkdir -p "$src"
cp "$repo_root/copier.yml" "$src/copier.yml"; cp -R "$repo_root/template" "$src/template"
tpl="$repo_root/template/apps/{% if front_tech == 'expo' %}mobile{% endif %}"
render() { # <nom> <nom du projet> [clé=valeur...]
  local name="$1" title="$2"; shift 2
  local data=() kv
  for kv in "$@"; do data+=(--data "$kv"); done
  copier copy --defaults --trust --data project_name="$title" --data scope_profile=fullstack --data front_tech=expo --data starter_code=true \
    ${data[@]+"${data[@]}"} "$src" "$tmp/$name" >"$tmp/$name.render.log" 2>&1 || { sed -n '1,30p' "$tmp/$name.render.log"; fail "$name : rendu en échec"; }
}
render pair pair back_tech=go
p="$tmp/pair"; app="$p/apps/mobile"

echo "═══ Pile (§ 7), MNT-2 : bibliothèques et versions figées ═══"
for dep in expo-router expo-auth-session expo-secure-store @tanstack/react-query react-hook-form zod @hookform/resolvers nativewind @rn-primitives/slot openapi-fetch i18next expo-localization; do
  jq -e --arg d "$dep" '.dependencies[$d]' "$app/package.json" >/dev/null || fail "Pile : $dep absente"
done
for dep in jest jest-expo @testing-library/react-native typescript eslint prettier @playwright/test @axe-core/playwright @react-native-reusables/cli; do
  jq -e --arg d "$dep" '.devDependencies[$d]' "$app/package.json" >/dev/null || fail "Pile : outil $dep absent"
done
for pkg in "$app" "$p/packages/api-client"; do
  bad="$(jq -r '[.dependencies // {}, .devDependencies // {}, .overrides // {}] | add | to_entries[] | select(.value | test("^[0-9]+\\.[0-9]+\\.[0-9]+$") | not) | .key' "$pkg/package.json")"
  [[ -z "$bad" ]] || fail "MNT-2 : version non figée dans ${pkg#"$p"/} : $bad"
  diff <(jq -S '[.dependencies, .devDependencies]' "$pkg/package.json") <(jq -S '.packages[""] | [.dependencies, .devDependencies]' "$pkg/package-lock.json") >/dev/null \
    || fail "MNT-2 : ${pkg#"$p"/}/package-lock.json ne correspond pas à package.json"
done
grep -qE '^NODE_IMAGE +:= node:[0-9.]+-[a-z-]+@sha256:[0-9a-f]{64}$' "$app/Makefile" || fail "MNT-2 : image Node non figée par empreinte"
yq -e '.updates[] | select(.package-ecosystem == "npm") | .directories | (contains(["/apps/*"]) and contains(["/packages/*"]))' "$p/.github/dependabot.yml" >/dev/null || fail "MNT-2 : Dependabot npm absent"
ok "bibliothèques de la pile présentes, versions exactes, verrouillages alignés, image Node par empreinte, Dependabot npm"

echo "═══ Révision de l'opérateur : react-native-reusables sur NativeWind ═══"
[[ "$(jq -r '.aliases.ui' "$app/components.json")" == '@/ui/primitives' ]] || fail "reusables : components.json ne vise pas ui/primitives"
for c in alert button card icon input label separator skeleton text textarea; do [[ -f "$app/ui/primitives/$c.tsx" ]] || fail "reusables : composant $c absent"; done
gq 'cva(' "$app/ui/primitives/button.tsx" && gq "from '@rn-primitives/slot'" "$app/ui/primitives/text.tsx" || fail "reusables : composants d'une autre origine"
# Aucun écran ni composant ne dessine de bouton, de texte ou de champ natif à côté de la bibliothèque.
bad="$(grep -rlE "import \{[^}]*\b(Text|TextInput|Button|TouchableOpacity|TouchableHighlight|Pressable)\b[^}]*\} from 'react-native'" "$app/app" "$app/features" "$app/ui/common" "$app/ui/partials" | grep -v '\.test\.tsx$' || true)"
[[ -z "$bad" ]] || fail "reusables : composant natif employé à côté de la bibliothèque : $bad"
gq -rE 'StyleSheet' "$app/app" "$app/features" "$app/ui" && fail "reusables : StyleSheet employé au lieu de NativeWind"
gq -F 'react-native-reusables' "$p/.ai/rules/tech-expo.md" && gq -F ', imposé.' "$p/.ai/rules/tech-expo.md" || fail "reusables : la règle tech-expo ne l'impose pas"
gq -F "ou NativeWind si déjà en place" "$p/.ai/rules/tech-expo.md" && fail "reusables : la règle propose encore un choix"
jq -e '(.revision | test("^[0-9a-f]{40}$")) and (.components | length == 10) and ([.components[].sha256 | test("^[0-9a-f]{64}$")] | all)' "$app/scripts/reusables.json" >/dev/null || fail "reusables : révision amont ou empreintes absentes"
gq 'node scripts/check-reusables.mjs' "$app/package.json" || fail "reusables : contrôle de provenance absent de make lint"
ok "dix composants de révision amont figée, jetons NativeWind, aucun composant natif concurrent, règle qui l'impose"

echo "═══ Contenu minimal (§ 7), ARC-1, ARC-4 ═══"
want="$( (cd "$tpl" && find . -type f) | sed -e 's#^\./##' -e 's#\.jinja$##' | sort)"
got="$( (cd "$app" && find . -type f) | sed 's#^\./##' | sort)"
[[ "$got" == "$want" ]] || fail "ARC-1 : apps/mobile diffère du socle : $(diff <(echo "$want") <(echo "$got") | sed -n '1,5p')"
section="$(sed -n '/^## Structure des dossiers/,/^## /p' "$p/.ai/rules/tech-expo.md")"
dirs() { (cd "$1" && find . -mindepth 1 -maxdepth 1 -type d | sed 's#^\./##' | sort | tr '\n' ' '); }
rule_dirs() { grep -oE "\`$1[a-z0-9]+/" <<<"$section" | sed -E "s#^\`$1##; s#/\$##" | sort -u | tr '\n' ' '; }
[[ "$(dirs "$app/lib")" == "$(rule_dirs 'lib/')" ]] || fail "ARC-1 : lib/ ($(dirs "$app/lib")) ≠ règle ($(rule_dirs 'lib/'))"
[[ "$(dirs "$app/ui")" == "$(rule_dirs 'ui/')" ]] || fail "ARC-1 : ui/ ($(dirs "$app/ui")) ≠ règle ($(rule_dirs 'ui/'))"
[[ "$(dirs "$app")" == "app assets e2e features lib scripts theme ui " ]] || fail "ARC-1 : dossiers de premier niveau : $(dirs "$app")"
for d in app e2e features scripts theme; do grep -qE "\`$d/" <<<"$section" || fail "ARC-1 : $d/ absent de la règle"; done
for f in "$app"/features/*; do
  for e in components hooks api.ts i18n.ts; do [[ -e "$f/$e" ]] || fail "ARC-1 : $(basename "$f") sans $e"; done
done
for f in 'app/_layout.tsx' 'app/(auth)/sign-in.tsx' 'app/(app)/index.tsx' 'app/(app)/profile.tsx' 'app/(app)/notes/new.tsx' 'app/(app)/notes/[id].tsx' \
  lib/auth/session.native.ts lib/auth/session.web.ts lib/api/client.ts lib/i18n/index.ts theme/global.css theme/index.ts features/notes/noteSchema.ts \
  features/notes/noteSchema.test.ts features/notes/components/NoteList.test.tsx features/notes/components/NoteEditor.test.tsx eas.json app.config.ts jest.config.js; do
  [[ -f "$app/$f" ]] || fail "Contenu minimal : $f absent"
done
[[ -f "$p/packages/api-client/src/schema.ts" ]] || fail "Contenu minimal : client généré absent"
ok "rendu identique au socle, dossiers de lib/ et ui/ égaux à la règle, module notes complet et testé"

echo "═══ AUT-8, GEN-4 : fournisseur par configuration, identifiants accordés ═══"
for title in 'Mon Appli 2' '42 jours' "L'app"; do
  n="id-$(printf '%s' "$title" | cksum | cut -d' ' -f1)"; render "$n" "$title"
  id="$(sed -n "s/^const APP_ID = '\(.*\)';/\1/p" "$tmp/$n/apps/mobile/app.config.ts")"
  grep -qE '^com\.example\.[a-z][a-z0-9]*$' <<<"$id" || fail "AUT-8 : identifiant invalide pour « $title » : $id"
  jq -e --arg u "$id://auth/callback" '.clients[] | select(.clientId == "app") | .redirectUris | index($u)' "$tmp/$n/infra/idp/realm-app.json" >/dev/null \
    || fail "AUT-8 : $id://auth/callback absente du royaume pour « $title »"
done
render noexpo noexpo front_tech=react
gq 'com.example' "$tmp/noexpo/infra/idp/realm-app.json" && fail "AUT-8 : retour natif déclaré sans front Expo"
gq 'process.env.OIDC_ISSUER' "$app/app.config.ts" && gq 'process.env.OIDC_CLIENT_ID' "$app/app.config.ts" || fail "AUT-8 : émetteur ou client non lus de l'environnement"
gq -rnE "localhost:8080|realms/app" "$app/lib" "$app/features" "$app/app" --include='*.ts' --include='*.tsx' --exclude='*.test.*' --exclude-dir=testing && fail "AUT-8 : fournisseur écrit dans le code"
ok "identifiant valide pour tout nom de projet, retour natif accordé au royaume, émetteur et client par configuration"

echo "═══ REU-1 : registre des composants ═══"
for f in "$app"/ui/common/*.tsx "$app"/ui/partials/*.tsx; do
  case "$f" in *.test.tsx) continue ;; esac
  while read -r c; do gq -E "^- .*\b$c\b.*\`ui/" "$p/docs/design-system-registry.md" || fail "REU-1 : $c absent du registre"; done < <(sed -nE 's/^export function ([A-Z][A-Za-z]+).*/\1/p' "$f")
done
for f in "$app"/ui/primitives/*.tsx; do b="$(basename "$f" .tsx)"; gq -iE "^- .*\b$b\b" "$p/docs/design-system-registry.md" || fail "REU-1 : primitive $b absente du registre"; done
ok "chaque composant livré figure au registre"

echo "═══ SEC-8 : référentiel, chaque preuve existe ═══"
check_front_baseline() { # <projet> <mention> : affiche le nombre de lignes
  local n=0 line proofs proof file name
  while IFS= read -r line; do
    n=$((n + 1)); proofs="${line##* | }"
    if gq -F "$2" <<<"$proofs"; then continue; fi
    gq '`' <<<"$proofs" || fail "SEC-8 : ligne sans preuve ni mention : $line"
    while IFS= read -r proof; do
      file="${proof%%::*}"
      [[ -f "$1/$file" ]] || fail "SEC-8 : fichier introuvable : $proof"
      # Un fichier seul ne prouve rien, sauf un contrôle qui échoue de lui-même
      # sur la faute (les témoins plus bas le constatent) : sinon test ou cible nommés.
      if [[ "$proof" != *::* ]]; then
        case "$file" in
          apps/mobile/scripts/check-architecture.mjs | apps/mobile/scripts/check-reusables.mjs | apps/mobile/eslint.config.js) continue ;;
          *) fail "SEC-8 : preuve par simple fichier, sans test ni contrôle nommé : $proof" ;;
        esac
      fi
      name="${proof#*::}"
      case "$file" in
        */Makefile) gq -E "^$name:" "$1/$file" || fail "SEC-8 : cible introuvable : $proof" ;;
        *) gq -F "$name" "$1/$file" || fail "SEC-8 : test introuvable : $proof" ;;
      esac
    done < <(grep -oE '`[^`]+`' <<<"$proofs" | tr -d '`')
  done < <(grep -E '^\| (MASVS-|Web V)' "$1/docs/security-baseline.md")
  echo "$n"
}
n_fr="$(check_front_baseline "$p" 'à la charge du projet')"
render en en commit_language=en
n_en="$(check_front_baseline "$tmp/en" "project's responsibility")"
[[ "$n_fr" == "$n_en" ]] || fail "SEC-8 : versions française ($n_fr) et anglaise ($n_en) différentes"
# Témoin : une preuve ramenée à un simple fichier est refusée.
cp "$p/docs/security-baseline.md" "$tmp/baseline.md"
sed -i.bak -E 's#`apps/mobile/lib/config/appConfig.test.ts::asks for no permission[^`]*`#`apps/mobile/app.config.ts`#' "$p/docs/security-baseline.md"; rm -f "$p/docs/security-baseline.md.bak"
cmp -s "$tmp/baseline.md" "$p/docs/security-baseline.md" && fail "SEC-8 : témoin de preuve nue non planté"
(check_front_baseline "$p" 'à la charge du projet') >"$tmp/bare.log" 2>&1 && fail "SEC-8 : preuve par simple fichier acceptée"
gq -F 'preuve par simple fichier' "$tmp/bare.log" || { cat "$tmp/bare.log"; fail "SEC-8 : rouge pour une autre raison"; }
cp "$tmp/baseline.md" "$p/docs/security-baseline.md"
want_masvs="$(printf 'MASVS-%s\n' AUTH-{1..3} CODE-{1..4} CRYPTO-{1..2} NETWORK-{1..2} PLATFORM-{1..3} PRIVACY-{1..4} RESILIENCE-{1..4} STORAGE-{1..2} | sort)"
[[ "$(grep -oE '^\| MASVS-[A-Z]+-[0-9]' "$p/docs/security-baseline.md" | cut -c3- | sort)" == "$want_masvs" ]] || fail "SEC-8 : les 24 contrôles MASVS 2 ne figurent pas chacun une fois"
# Exigences ASVS de niveau 2 qui portent sur le navigateur ou sur l'application web
# elle-même : toutes présentes, avec ou sans back.
want_web="$(printf 'Web V%s\n' 1.14.6 2.1.1 3.1.1 3.2.3 3.3.1 4.2.2 5.1.5 5.2.4 5.3.3 5.3.6 7.4.1 8.2.1 8.2.2 8.2.3 8.3.1 9.1.1 12.6.1 14.2.1 14.2.3 14.4.3 14.4.6 14.4.7 14.5.3 | sort)"
render front-alone front-alone
for proj in "$p" "$tmp/en" "$tmp/front-alone"; do
  [[ "$(grep -oE '^\| Web V[0-9.]+' "$proj/docs/security-baseline.md" | cut -c3- | sort)" == "$want_web" ]] || fail "SEC-8 : exigences web manquantes ou en trop ($(basename "$proj"))"
done
gq 'Chacune des 259 exigences' "$p/docs/security-baseline.md" || fail "SEC-8 : introduction du back absente"
gq 'Chacune des 259 exigences' "$tmp/front-alone/docs/security-baseline.md" && fail "SEC-8 : un front seul annonce les 259 exigences du back"
ok "$n_fr lignes du front : preuve existante ou « à la charge du projet », FR et EN ; 24 contrôles MASVS"

echo "═══ MNT-3, MOD-1, EXP-2 : README, procédure, stores ═══"
for s in '## Démarrer' '## Structure' '## Ajouter une feature' '## Variables' '## Déployer et publier sur les stores' "## Retirer l'exemple"; do gq -F "$s" "$app/README.md" || fail "MNT-3 : section « $s » absente"; done
gq -F '## Adding a feature' "$tmp/en/apps/mobile/README.md" || fail "D12 : README non rendu dans la langue du projet"
[[ "$(sed -n '/^## Ajouter une feature/,/^## Variables/p' "$app/README.md" | wc -l | tr -d ' ')" -le 60 ]] || fail "MOD-1 : procédure de plus d'une page"
for prof in development preview production; do jq -e --arg x "$prof" '.build[$x].channel == $x' "$app/eas.json" >/dev/null || fail "EXP-2 : profil $prof absent"; done
jq -e '.build.development.developmentClient == true and .build.production.autoIncrement == true' "$app/eas.json" >/dev/null || fail "EXP-2 : profils incomplets"
gq "runtimeVersion: { policy: 'appVersion' }" "$app/app.config.ts" || fail "EXP-2 : version d'exécution non explicite"
for v in PUBLIC_BASE_URL OIDC_ISSUER OIDC_CLIENT_ID; do gq "^$v=" "$p/.env.example" && gq -F "\`$v\`" "$app/README.md" || fail "MNT-3 : $v non documentée"; done
# D13 : une commande du guide n'ajoute jamais de version flottante.
for readme in "$app/README.md" "$tmp/en/apps/mobile/README.md"; do
  floating="$(grep -oE 'expo install [^`]+' "$readme" | tr ' ' '\n' | grep -E '^[a-z@][a-z0-9@/._-]*$' | grep -vE '^(expo|install)$' | grep -vE '@[0-9]+\.[0-9]+\.[0-9]+$' || true)"
  [[ -z "$floating" ]] || fail "D13 : le guide installe sans version exacte : $floating ($readme)"
done
ok "README en six sections (FR et EN), procédure d'une page, trois profils EAS, version d'exécution, variables, versions exactes"

echo "═══ D2 : génération unique ═══"
repo="$tmp/repo"; mkdir "$repo"; cp "$repo_root/copier.yml" "$repo/"; cp -R "$repo_root/template" "$repo/template"
g() { git -C "$1" -c user.email=t@t -c user.name=t "${@:2}"; }
g "$repo" init -q; g "$repo" add -A; g "$repo" commit -qm v1; g "$repo" tag v999.0.0
copier copy --defaults --trust --data project_name=upd --data scope_profile=fullstack --data front_tech=expo --data starter_code=true "$repo" "$tmp/upd" >/dev/null 2>&1 || fail "D2 : rendu en échec"
g "$tmp/upd" init -q; echo '// projet' >> "$tmp/upd/apps/mobile/app.config.ts"; rm "$tmp/upd/apps/mobile/eas.json"; g "$tmp/upd" add -A; g "$tmp/upd" commit -qm v1
echo '// v2' >> "$repo/template/apps/{% if front_tech == 'expo' %}mobile{% endif %}/app.config.ts.jinja"; g "$repo" commit -qam v2; g "$repo" tag v999.0.1
(cd "$tmp/upd" && copier update --defaults --trust >"$tmp/upd.log" 2>&1) || { tail -20 "$tmp/upd.log"; fail "D2 : copier update en échec"; }
gq '// projet' "$tmp/upd/apps/mobile/app.config.ts" && ! gq '// v2' "$tmp/upd/apps/mobile/app.config.ts" || fail "D2 : code réécrit par copier update"
[[ ! -e "$tmp/upd/apps/mobile/eas.json" && -z "$(find "$tmp/upd" -name '*.rej')" ]] || fail "D2 : fichier recréé ou .rej"
ok "copier update : code modifié intact, fichier supprimé non recréé, aucun .rej"

echo "═══ remove-example : tout ou rien ═══"
render atom atom; aa="$tmp/atom/apps/mobile"; rm "$aa/lib/i18n/i18n.test.ts"
(cd "$aa" && node scripts/remove-example.mjs) >"$tmp/atom.log" 2>&1 && fail "remove-example : vert alors qu'un fichier à modifier manque"
[[ -d "$aa/features/notes" && -d "$aa/app/(app)/notes" ]] && gq 'example:begin' "$aa/app/_layout.tsx" || fail "remove-example : un échec laisse l'exemple à moitié retiré"
ok "un fichier manquant arrête le retrait avant toute suppression"

if [[ "$live" != 1 ]]; then
  echo "  ⏭️  volet réel sauté (AIC_STARTER_LIVE=1, Docker, Node, Chromium de Playwright)"
  echo "✅ test-starter-expo-app PASS (hors ligne)"; exit 0
fi

# ─── Volet réel ───
for port in 3000 8000 8080; do
  node -e "const s=require('net').createServer();s.once('error',()=>process.exit(1));s.listen($port,'127.0.0.1',()=>s.close())" || fail "volet réel : port $port occupé"
done
free_port() { node -e "const s=require('net').createServer();s.listen(0,'127.0.0.1',()=>{console.log(s.address().port);s.close()})"; }
isolate() { # <projet>
  local port; port="$(free_port)"
  sed -e "s/^POSTGRES_PORT=.*/POSTGRES_PORT=$port/" -e "s/localhost:5432/localhost:$port/g" "$1/.env.example" > "$1/.env"
  printf 'COMPOSE_PROJECT_NAME=%s\n' "aic-expo-$(basename "$1")-$$" >> "$1/.env"
  g "$1" init -q; g "$1" add -A; g "$1" commit -qm init; live_projects+=("$1")
}
isolate "$p"

echo "═══ QLT-1 : make check sur une paire Go × Expo neuve ═══"
make -C "$p" check >"$tmp/check.log" 2>&1 || { tail -40 "$tmp/check.log"; fail "QLT-1 : make check rouge sur un rendu neuf"; }
for line in 'check-architecture: ' 'same fingerprint' 'found 0 vulnerabilities' 'VERDICT CTR-4 pass'; do gq -F "$line" "$tmp/check.log" || fail "QLT-1 : « $line » absent de make check"; done
make -C "$p" gen-client >"$tmp/gen.log" 2>&1 || { tail -5 "$tmp/gen.log"; fail "REU-2 : make gen-client en échec"; }
[[ -z "$(g "$p" status --porcelain)" ]] || { g "$p" status --short; fail "REU-2 : make check ou gen-client laisse une différence"; }
ok "make check vert (front, back, contrat, conformité), client régénéré sans différence"

echo "═══ Témoins : chaque contrôle détecte la faute plantée ═══"
witness() { # <exigence> <cible> <motif attendu> <fichier> <contenu>
  local rc=0
  mkdir -p "$(dirname "$app/$4")"; printf '%s\n' "$5" > "$app/$4"
  make -C "$app" "$2" >"$tmp/witness.log" 2>&1 || rc=$?
  g "$p" checkout -q -- apps/mobile; g "$p" clean -fdq -- apps/mobile/app apps/mobile/features apps/mobile/ui apps/mobile/lib apps/mobile/theme
  [[ "$rc" -ne 0 ]] && gq -F "$3" "$tmp/witness.log" || { tail -15 "$tmp/witness.log"; fail "$1 : témoin non détecté ($4, rc=$rc)"; }
}
fmt="import { View } from 'react-native';"
# Le contrôle d'architecture passe après tsc, ESLint et Prettier : il est lancé seul ici.
arch() { # <exigence> <motif> <fichier> <contenu>
  local rc=0
  mkdir -p "$(dirname "$app/$3")"; printf '%s\n' "$4" > "$app/$3"
  (cd "$app" && node scripts/check-architecture.mjs) >"$tmp/arch.log" 2>&1 || rc=$?
  g "$p" checkout -q -- apps/mobile; g "$p" clean -fdq -- apps/mobile/app apps/mobile/features apps/mobile/ui apps/mobile/lib apps/mobile/theme
  [[ "$rc" -eq 1 ]] && gq -F "$2" "$tmp/arch.log" || { cat "$tmp/arch.log"; fail "$1 : témoin non détecté ($3, rc=$rc)"; }
}
(cd "$app" && npm ci --no-audit --no-fund >"$tmp/npmci.log" 2>&1) || { tail -5 "$tmp/npmci.log"; fail "dépendances locales non installées"; }
(cd "$app" && node scripts/check-architecture.mjs) >/dev/null || fail "ARC-2 : contrôle d'architecture rouge sans faute"
arch ARC-2 'a feature never imports another one' features/other/api.ts "import { listNotes } from '@/features/notes/api'; export const x = listNotes;"
arch ARC-2 'ui/ depends on ui/ and theme/ only' ui/common/Bad.tsx "import { useApi } from '@/lib/api/context'; export const y = useApi;"
arch ARC-2 'lib/ never depends on' lib/api/up.ts "import { notesTexts } from '@/features/notes/i18n'; export const n = notesTexts;"
arch ARC-2 'no network nor token in app/' 'app/(app)/bad.tsx' "import { useApi } from '@/lib/api/context'; export default useApi;"
arch ARC-2 'no network nor token in app/' 'app/(app)/raw.tsx' "import createClient from 'openapi-fetch'; export default createClient;"
arch ARC-2 'fetch() outside lib/api and lib/auth' 'app/(app)/fetch.tsx' "export default async function load() { return fetch('https://example.com/v1/me'); }"
arch ARC-3 'mutable global state is forbidden' lib/api/state.ts "export let counter = 0;"
arch ARC-3 'assignment to globalThis' lib/api/state2.ts "export const s = () => { (globalThis as any).x = 1; globalThis.name = 'x'; };"
arch PRF-4 'ScrollView + map' features/notes/components/L.tsx "import { ScrollView, View } from 'react-native'; export const L = (p: { a: string[] }) => <ScrollView>{p.a.map((s) => <View key={s} />)}</ScrollView>;"
arch PRF-4 'images are sized' features/notes/components/I.tsx "import { Image } from 'expo-image'; export const I = () => <Image source='x' />;"
arch UX-1 'use a translation key' features/notes/components/T.tsx "$fmt export const T = () => <View>Hello</View>;"
arch UX-1 'use a token of theme/' ui/common/R.tsx "$fmt export const R = () => <View style={{ backgroundColor: '#ff0000' }} />;"
arch AUT-6 'localStorage' lib/auth/leak.ts "export const s = () => localStorage.getItem('t');"
arch AUT-5 'expo-secure-store outside lib/storage' features/notes/leak.ts "import * as S from 'expo-secure-store'; export const s = S;"
arch ARC-3 'mutates the module-level value' lib/api/shared.ts "export const shared = { user: '' }; export const set = (v: string) => { shared.user = v; };"
arch ARC-3 'mutates the module-level value' lib/api/shared2.ts "const seen = new Set<string>(); export const remember = (v: string) => seen.add(v);"
arch PRF-4 'every icon imported' ui/common/Ic.tsx "import { ArrowLeft } from 'lucide-react-native'; export const I = ArrowLeft;"
arch SEC-8 'embedded web view' lib/native/web.ts "import { WebView } from 'react-native-webview'; export const w = WebView;"
arch SEC-8 'ASVS V1.14.6' features/notes/components/F.tsx "export const F = () => <iframe src='https://example.com' />;"
arch SEC-8 'ASVS V1.14.6' ui/common/O.tsx "export const O = () => <object data='x.swf' />;"
(cd "$app" && node scripts/check-reusables.mjs --upstream) >"$tmp/up.log" 2>&1 || { cat "$tmp/up.log"; fail "reusables : empreintes différentes de la révision amont"; }
sed -i.bak 's/min-h-11 px-4/min-h-10 px-4/' "$app/ui/primitives/button.tsx"; rm -f "$app/ui/primitives/button.tsx.bak"
(cd "$app" && node scripts/check-reusables.mjs) >"$tmp/re.log" 2>&1 && fail "reusables : composant modifié non détecté"
g "$p" checkout -q -- apps/mobile
witness MNT-1 lint 'TS2322' lib/api/type.ts "export const wrong: number = 'text';"
witness MNT-1 lint 'no-console' lib/api/log.ts "console.log('x');"
witness SEC-8 lint 'no-eval' lib/api/dyn.ts "export const run = (code: string): unknown => eval(code);"
witness SEC-8 lint 'no-new-func' lib/api/dyn2.ts "export const run = new Function('return 1');"
witness MNT-1 lint 'Code style issues' lib/api/style.ts 'export const  badly = "formatted"'
sed -i.bak 's/lines: 80/lines: 101/' "$app/jest.config.js"; rm -f "$app/jest.config.js.bak"
make -C "$app" test >"$tmp/cov.log" 2>&1 && fail "QLT-2 : seuil de couverture non imposé"
gq -E 'Coverage for lines \([0-9.]+%\) does not meet "global" threshold \(101%\)' "$tmp/cov.log" || { tail -5 "$tmp/cov.log"; fail "QLT-2 : make test rouge pour une autre raison"; }
g "$p" checkout -q -- apps/mobile
# QLT-2 porte sur la logique métier et sur la session, chacune à part : de la
# logique non testée dans l'une est refusée même quand le total reste au-dessus.
uncovered() { printf 'export function unused(v: number): number {\n  let n = v;\n'; for i in $(seq "$1"); do printf '  n += %s;\n' "$i"; done; printf '  return n;\n}\n'; }
witness QLT-2 test 'does not meet "./lib/auth/" threshold (80%)' lib/auth/unused.ts "$(uncovered 60)"
witness QLT-2 test 'does not meet "./features/" threshold (80%)' features/notes/unused.ts "$(uncovered 40)"
# MASVS-PRIVACY-1 : une permission ajoutée sans être déclarée au référentiel est refusée.
sed -i.bak "s/      permissions: \[\],/      permissions: ['ACCESS_FINE_LOCATION'],/" "$app/app.config.ts"; rm -f "$app/app.config.ts.bak"
gq ACCESS_FINE_LOCATION "$app/app.config.ts" || fail "PRIVACY-1 : témoin non planté"
make -C "$app" test >"$tmp/perm.log" 2>&1 && fail "PRIVACY-1 : permission ajoutée non détectée"
gq -F 'MASVS-PRIVACY-1' "$tmp/perm.log" || { tail -15 "$tmp/perm.log"; fail "PRIVACY-1 : rouge pour une autre raison"; }
g "$p" checkout -q -- apps/mobile
# MNT-2 : chaque octet compte, bytecode Hermes compris ; sans le relais, deux
# constructions diffèrent et make build les refuse.
fp="$(cd "$app" && node scripts/bundle-size.mjs dist --fingerprint)"; cp -R "$app/dist" "$tmp/distmut"
hbc="$(find "$tmp/distmut/ios" -name '*.hbc' | sed -n 1p)"; node -e "const fs=require('fs');const b=fs.readFileSync(process.argv[1]);b[b.length>>1]^=1;fs.writeFileSync(process.argv[1],b)" "$hbc"
[[ "$(cd "$app" && node scripts/bundle-size.mjs "$tmp/distmut" --fingerprint)" != "$fp" ]] || fail "MNT-2 : octet du bytecode modifié non détecté"
sed -i.bak '/REACT_NATIVE_OVERRIDE_HERMES_DIR = relay/d' "$app/scripts/build.mjs"; rm -f "$app/scripts/build.mjs.bak"
make -C "$app" build >"$tmp/norelay.log" 2>&1 && fail "MNT-2 : deux constructions différentes acceptées"
gq 'the build is not reproducible' "$tmp/norelay.log" || { tail -5 "$tmp/norelay.log"; fail "MNT-2 : rouge pour une autre raison"; }
g "$p" checkout -q -- apps/mobile; make -C "$app" build >"$tmp/rebuild.log" 2>&1 || { tail -5 "$tmp/rebuild.log"; fail "MNT-2 : construction rouge"; }
# Ajout d'une primitive à la révision figée : provenance verte, mais le composant
# ne compile qu'avec ses dépendances, installées à version exacte, puis make lint.
(cd "$app" && node scripts/check-reusables.mjs --add progress && node scripts/check-reusables.mjs) >"$tmp/add.log" 2>&1 || { cat "$tmp/add.log"; fail "reusables : procédure d'ajout en échec"; }
install="$(sed -n 's/^check-reusables: install first: \(npm install --save-exact [^,]*\), then make lint$/\1/p' "$tmp/add.log")"
[[ -n "$install" ]] || { cat "$tmp/add.log"; fail "reusables : dépendances du composant ajouté non indiquées"; }
make -C "$app" lint >"$tmp/add-lint.log" 2>&1 && fail "reusables : composant ajouté accepté sans ses dépendances"
gq -F 'TS2307' "$tmp/add-lint.log" || { tail -10 "$tmp/add-lint.log"; fail "reusables : make lint rouge pour une autre raison"; }
(cd "$app" && $install --package-lock-only --ignore-scripts --no-audit --no-fund) >"$tmp/add-npm.log" 2>&1 || { tail -5 "$tmp/add-npm.log"; fail "reusables : dépendances non installées"; }
jq -e '.dependencies["@rn-primitives/progress"] | test("^[0-9]+\\.[0-9]+\\.[0-9]+$")' "$app/package.json" >/dev/null || fail "reusables : dépendance ajoutée sans version exacte"
make -C "$app" lint >"$tmp/add-lint2.log" 2>&1 || { tail -15 "$tmp/add-lint2.log"; fail "reusables : composant ajouté, dépendances installées, make lint rouge"; }
g "$p" checkout -q -- apps/mobile; g "$p" clean -fdq -- apps/mobile/ui
jq 'map_values(. * 0.8 | floor)' "$app/scripts/bundle-reference.json" > "$tmp/ref.json"; cp "$tmp/ref.json" "$app/scripts/bundle-reference.json"
(cd "$app" && node scripts/bundle-size.mjs dist) >"$tmp/size.log" 2>&1 && fail "PRF-4 : +25 % non détecté"
make -C "$app" bundle-reference >"$tmp/newref.log" 2>&1 || { tail -5 "$tmp/newref.log"; fail "PRF-4 : make bundle-reference bloquée par l'ancienne référence"; }
(cd "$app" && node scripts/bundle-size.mjs dist) >/dev/null || fail "PRF-4 : référence non enregistrée"
gq 'exceeds +20 %' "$tmp/size.log" || { cat "$tmp/size.log"; fail "PRF-4 : rouge pour une autre raison"; }
g "$p" checkout -q -- apps/mobile
# PRF-4 : chaque écran a son propre fichier web, non vide ; des fichiers vides, ou un
# écran regroupé dans le paquet initial, sont refusés.
web_js="_expo/static/js/web"
rm -rf "$tmp/distempty"; cp -R "$app/dist" "$tmp/distempty"
for f in "$tmp/distempty/web/$web_js"/{index,profile,new,\[id\],sign-in,+not-found}-*.js; do : > "$f"; done
(cd "$app" && node scripts/bundle-size.mjs "$tmp/distempty") >"$tmp/empty.log" 2>&1 && fail "PRF-4 : fichiers d'écran vides acceptés"
gq 'screens are not loaded on demand' "$tmp/empty.log" || { cat "$tmp/empty.log"; fail "PRF-4 : rouge pour une autre raison"; }
rm -rf "$tmp/distgrouped"; cp -R "$app/dist" "$tmp/distgrouped"; rm "$tmp/distgrouped/web/$web_js"/profile-*.js
for i in 1 2; do printf '__d(function(){},%s,[]);\n' "$i" > "$tmp/distgrouped/web/$web_js/extra$i-00000000000000000000000000000000.js"; done
(cd "$app" && node scripts/bundle-size.mjs "$tmp/distgrouped") >"$tmp/grouped.log" 2>&1 && fail "PRF-4 : écran regroupé dans le paquet initial accepté"
gq 'profile' "$tmp/grouped.log" || { cat "$tmp/grouped.log"; fail "PRF-4 : écran manquant non nommé"; }
(cd "$app" && npm install --package-lock-only --ignore-scripts --save-exact minimist@1.2.5 >/dev/null 2>&1) || fail "SEC-6 : témoin non installé"
make -C "$app" audit >"$tmp/audit.log" 2>&1 && fail "SEC-6 : dépendance vulnérable non détectée"
gq minimist "$tmp/audit.log" || { tail -5 "$tmp/audit.log"; fail "SEC-6 : rouge pour une autre raison"; }
g "$p" checkout -q -- apps/mobile
scan() { local d="$tmp/scan"; rm -rf "$d"; mkdir "$d"; (cd "$p" && git ls-files -z | xargs -0 -I{} sh -c 'mkdir -p "$2/$(dirname "$1")" && cp "$1" "$2/$1"' _ {} "$d"); docker run --rm -v "$d:/repo:ro" zricethezav/gitleaks:v8.30.1 dir /repo --no-banner --redact >"$tmp/gitleaks.log" 2>&1; }
scan || { cat "$tmp/gitleaks.log"; fail "SEC-5 : secret signalé dans le rendu"; }
printf "export const t = 'ghp_%s';\n" "$(printf 'aB3dE5gH7jK9mN1pQ3sT5vW7yZ9bC1dF3hJ5')" > "$app/lib/api/secret.ts"; g "$p" add -A
scan && fail "SEC-5 : secret planté non détecté"
g "$p" reset -q --hard
ok "35 témoins rouges : frontières, globales, état de module, icônes, provenance, listes, images, textes, couleurs, stockage, contenu embarqué, typage, analyse, format, couverture (totale, métier, session), permission, taille, vulnérabilité, secret"

echo "═══ make dev : services, back et front ═══"
make -C "$p" dev >"$tmp/dev.log" 2>&1 & dev=$!; pids+=("$dev")
for _ in $(seq 1 120); do curl -sf http://localhost:8000/readyz >/dev/null 2>&1 && curl -sf http://localhost:3000/ >/dev/null 2>&1 && break; kill -0 "$dev" 2>/dev/null || break; sleep 3; done
curl -sf http://localhost:8000/readyz >/dev/null && curl -s http://localhost:3000/ | gq -i '<div id="root"' || { tail -30 "$tmp/dev.log"; fail "make dev : back ou application injoignable"; }
pkill -TERM -P "$dev" 2>/dev/null || true; kill "$dev" 2>/dev/null || true; stop_port 8000; stop_port 3000
docker ps -q --filter "volume=$(volume_prefix "$p")-mobile-node-modules" | while read -r c; do docker rm -f "$c" >/dev/null 2>&1 || true; done
for _ in $(seq 1 30); do lsof -nP -iTCP:3000 -iTCP:8000 -sTCP:LISTEN >/dev/null 2>&1 || break; sleep 1; done
ok "make dev : back prêt sur 8000, application servie sur 3000"

echo "═══ CTR-5, AUT-5, AUT-6, UX-2 : scénarios web et natif contre le back Go et Keycloak ═══"
make -C "$p" infra-up >"$tmp/infra.log" 2>&1 || { tail -5 "$tmp/infra.log"; fail "services locaux non prêts"; }
make -C "$p/apps/api" dev >"$tmp/api.log" 2>&1 & pids+=("$!")
for _ in $(seq 1 60); do curl -sf http://localhost:8000/readyz >/dev/null 2>&1 && break; sleep 2; done
make -C "$app" e2e >"$tmp/e2e.log" 2>&1 || { tail -40 "$tmp/e2e.log"; fail "CTR-5 : scénario en échec"; }
gq '2 passed' "$tmp/e2e.log" && gq -E 'Tests: +1 passed, 1 total' "$tmp/e2e.log" || { tail -10 "$tmp/e2e.log"; fail "CTR-5 : un scénario n'a pas tourné"; }
gq -E 'alice|dev-only|access_token|refresh_token' "$tmp/e2e.log" && fail "PRV-1 : donnée personnelle ou jeton dans les journaux du front"
# PRV-1 : bob a supprimé son compte pendant une lecture ; seule alice reste en base.
left="$(docker compose -p "$(make -s -C "$p" compose-project)" --env-file "$p/.env" -f "$p/infra/compose.yaml" exec -T postgres psql -U app -d app -tAc 'select count(*) from users' | tr -d '[:space:]')"
[[ "$left" == 1 ]] || fail "PRV-1 : $left comptes en base au lieu d'un seul, le compte supprimé a été recréé"
ok "web (clavier, axe clair et sombre, cibles, cookie, CSRF, aucun jeton) et natif (PKCE, rotation, révocation) ; journaux propres"

echo "═══ MOD-1 : procédure d'ajout de feature exécutée ═══"
# Étape 1 : routes /v1/tasks au contrat (celles de notes, renommées), client régénéré.
yq -o=json '.' "$p/apps/api/openapi.yaml" | jq '
  def ren: walk(if type == "string" then gsub("Notes"; "Tasks") | gsub("Note"; "Task") | gsub("notes"; "tasks") | gsub("note"; "task") else . end);
  .paths["/v1/tasks"] = (.paths["/v1/notes"] | ren) | .paths["/v1/tasks/{id}"] = (.paths["/v1/notes/{id}"] | ren)
  | reduce ("Note", "NotePage", "NoteCreate", "NoteUpdate") as $n (.; .components.schemas[$n | sub("Note"; "Task")] = (.components.schemas[$n] | ren))
  | .components.parameters.TaskId = (.components.parameters.NoteId | ren)' | yq -P '.' > "$tmp/openapi.yaml"
cp "$tmp/openapi.yaml" "$p/apps/api/openapi.yaml"
make -C "$p" gen-client >"$tmp/mod1g.log" 2>&1 || { tail -5 "$tmp/mod1g.log"; fail "MOD-1 : make gen-client rouge"; }
# Étape 2 : copie et renommage simples, sans autre retouche.
cp -R "$app/features/notes" "$app/features/tasks"
(cd "$app/features/tasks" && mv noteSchema.ts taskSchema.ts && mv noteSchema.test.ts taskSchema.test.ts && for x in components/Note*; do mv "$x" "${x/Note/Task}"; done && mv hooks/useNotes.ts hooks/useTasks.ts)
find "$app/features/tasks" -type f -exec perl -pi -e 's/notes/tasks/g; s/Notes/Tasks/g; s/note/task/g; s/Note/Task/g' {} +
# Étapes 3 et 4 : textes inscrits, route.
(cd "$app" && perl -0pi -e "s#// example:begin\nimport \{ notesTexts#import { tasksTexts } from '\@/features/tasks/i18n';\n// example:begin\nimport { notesTexts#; s#    // example:begin\n    notes: notesTexts#    tasks: tasksTexts,\n    // example:begin\n    notes: notesTexts#" app/_layout.tsx \
  && perl -0pi -e "s#// example:begin\nimport \{ notesTexts#import { tasksTexts } from '\@/features/tasks/i18n';\n// example:begin\nimport { notesTexts#; s#      // example:begin\n      notes: notesTexts#      tasks: tasksTexts,\n      // example:begin\n      notes: notesTexts#" lib/testing/render.tsx \
  && mkdir 'app/(app)/tasks' && printf "%s\n" "import { useRouter } from 'expo-router';" "" "import { TaskEditor } from '@/features/tasks/components/TaskEditor';" "import { Screen } from '@/ui/partials/Screen';" "" "export default function NewTaskRoute() {" "  const router = useRouter();" "  return (" "    <Screen>" "      <TaskEditor onDone={() => router.back()} />" "    </Screen>" "  );" "}" > 'app/(app)/tasks/new.tsx' \
  && npx prettier --write --log-level warn app lib features)
make -C "$app" lint >"$tmp/mod1.log" 2>&1 || { tail -25 "$tmp/mod1.log"; fail "MOD-1 : lint rouge après la procédure"; }
make -C "$app" test >"$tmp/mod1t.log" 2>&1 || { tail -40 "$tmp/mod1t.log"; fail "MOD-1 : tests rouges après la procédure"; }
g "$p" reset -q --hard; g "$p" clean -fdq -- apps/mobile/app apps/mobile/features
ok "feature ajoutée en copiant notes : lint, frontières et tests verts"

echo "═══ remove-example sur une paire neuve ═══"
# Paire fraîchement rendue, comme le dit l'exigence. Sur la paire déjà réécrite par
# git juste avant, le conteneur a deux fois déclaré absent un fichier présent (cause
# non établie, worklog du 2026-11-29) : aucune nouvelle tentative, état relevé des
# deux côtés si cela revient.
render pair2 pair2 back_tech=go; isolate "$tmp/pair2"; p="$tmp/pair2"; app="$p/apps/mobile"
make -C "$p" remove-example >"$tmp/rm.log" 2>&1 || {
  tail -20 "$tmp/rm.log"; g "$p" status --short | sed -n '1,20p'; ls -la "$app/app"
  docker run --rm -v "$p:/project" "$(sed -n 's/^NODE_IMAGE *:= //p' "$app/Makefile")" ls -la /project/apps/mobile/app || true
  fail "remove-example en échec"; }
gq -rE "features/notes|notesTexts" "$app/app" "$app/lib" "$app/e2e" && fail "remove-example : l'exemple reste cité"
gq '/v1/notes' "$p/packages/api-client/src/schema.ts" && fail "remove-example : client non régénéré"
check_front_baseline "$p" 'à la charge du projet' >/dev/null
make -C "$p" check >"$tmp/check2.log" 2>&1 || { tail -40 "$tmp/check2.log"; fail "remove-example : make check rouge"; }
gq -F 'profile core' "$tmp/check2.log" || fail "remove-example : profil core non déduit"
ok "exemple retiré (front, back, contrat, client, référentiel), make check vert en profil core"
echo "✅ test-starter-expo-app PASS (volet réel compris)"
