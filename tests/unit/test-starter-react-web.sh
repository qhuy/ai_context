#!/bin/bash
# test-starter-react-web.sh — core/starter-react-web (lot 6 du cahier « socles
# techniques ») : le socle front React/Next rendu par `copier copy`
# (front_tech=react, starter_code=true), exigence par exigence.
#
# Volet hors ligne (copier, jq, yq, git, node) : pile et versions figées,
#   shadcn/ui imposé (révision de l'opérateur), contenu minimal, ARC-1, REU-1,
#   SEC-8 (chaque preuve existe, FR et EN), MOD-1, MNT-2, MNT-3, génération
#   unique (D2), retrait de l'exemple tout ou rien.
# Volet réel (AIC_STARTER_LIVE=1, Docker, Node local, Chromium de Playwright) :
#   make check sur une paire Go × React neuve (QLT-1), REU-2, témoins (ARC-2,
#   ARC-3, PRF-4, UX-1, SEC-5, SEC-6, QLT-2, MNT-1, MNT-2), make dev, scénario
#   Playwright contre le back Go et Keycloak (CTR-5, AUT-6, UX-2, PRV-1), MOD-1
#   exécutée, front seul (make gen-client, make check, retrait de l'exemple).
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
  echo "⏭️  test-starter-react-web SKIP ($bin absent)"; exit 0
done
if [[ "$live" == 1 ]]; then docker info >/dev/null 2>&1 || fail "AIC_STARTER_LIVE=1 demande Docker"; fi

unset DATABASE_URL TEST_DATABASE_URL COMPOSE_PROJECT_NAME POSTGRES_PORT
# Les commits de ce test ne lancent pas la maintenance automatique de git : elle
# recompacte les objets pendant que copier clone le dépôt (échec « failed to copy file »).
export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=maintenance.auto GIT_CONFIG_VALUE_0=false GIT_CONFIG_KEY_1=gc.auto GIT_CONFIG_VALUE_1=0
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-starter-react.XXXXXX")"
tmp="$(cd "$tmp" && pwd -P)"
pids=(); live_projects=()
volume_prefix() { printf '%s-%s' "$(basename "$1" | tr 'A-Z' 'a-z')" "$(printf '%s' "$1" | cksum | cut -d' ' -f1)"; }
# listeners <port> — processus qui écoutent. Sous Linux, lsof 4.95 ne voit pas un processus dont
# le nom contient une parenthèse, comme le serveur de Next.js, « next-server (v16) » : ss le voit.
listeners() {
  { lsof -nP -tiTCP:"$1" -sTCP:LISTEN 2>/dev/null || true
    ss -ltnpH "sport = :$1" 2>/dev/null | grep -oE 'pid=[0-9]+' | cut -d= -f2 || true # absent sur Mac
  } | sort -u
}
# Arrête le serveur qui écoute sur un port, seulement s'il tourne dans le dossier du test.
stop_port() {
  local pid cwd
  for pid in $(listeners "$1"); do
    if [[ -e "/proc/$pid/cwd" ]]; then cwd="$(readlink "/proc/$pid/cwd" || true)"
    else cwd="$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | sed -n 1p)"; fi
    case "$cwd" in "$tmp"/*) kill "$pid" 2>/dev/null || true ;; esac
  done
}
# Keeps the exit code of the test: an error stops the test in failure, even when the
# cleanup itself succeeds. bash 3.2 gives the trap $?=0 after an expansion error,
# hence the flag set by the planned ends only.
finished=0
cleanup() {
  local rc=$? p c
  [[ "$finished" == 1 || "$rc" -ne 0 ]] || rc=1
  stop_port 8000; stop_port 3000
  for p in ${pids[@]+"${pids[@]}"}; do pkill -TERM -P "$p" 2>/dev/null || true; kill "$p" 2>/dev/null || true; done
  # Only what the test started is stopped: its Node containers (run with --rm, so
  # they go away once stopped) and its Compose services. Nothing is deleted from
  # Docker (containers, networks, volumes and images are left as they are).
  for p in ${live_projects[@]+"${live_projects[@]}"}; do
    for c in $(docker ps -q --filter "volume=$(volume_prefix "$p")-web-node-modules" 2>/dev/null || true); do docker stop "$c" >/dev/null 2>&1 || true; done
    docker compose -p "$(make -s -C "$p" compose-project 2>/dev/null)" --env-file "$p/.env" -f "$p/infra/compose.yaml" down >/dev/null 2>&1 || true
  done
  chmod -R u+w "$tmp" 2>/dev/null || true
  rm -rf "$tmp"
  exit "$rc"
}
trap cleanup EXIT

src="$tmp/src"; mkdir -p "$src"
cp "$repo_root/copier.yml" "$src/copier.yml"; cp -R "$repo_root/template" "$src/template"
tpl="$repo_root/template/apps/{% if front_tech == 'react' %}web{% endif %}"
render() { # <nom> <nom du projet> [clé=valeur...]
  local name="$1" title="$2"; shift 2
  local data=() kv
  for kv in "$@"; do data+=(--data "$kv"); done
  copier copy --defaults --trust --data project_name="$title" --data scope_profile=fullstack --data front_tech=react --data starter_code=true \
    ${data[@]+"${data[@]}"} "$src" "$tmp/$name" >"$tmp/$name.render.log" 2>&1 || { sed -n '1,30p' "$tmp/$name.render.log"; fail "$name : rendu en échec"; }
}
render pair pair back_tech=go modules='["regles"]'
p="$tmp/pair"; app="$p/apps/web"
[[ -f "$app/package.json" ]] || fail "Pile : apps/web/package.json absent, le socle React n'est pas livré"

echo "═══ Pile (§ 7), MNT-2 : bibliothèques et versions figées ═══"
for dep in next react react-dom @tanstack/react-query @tanstack/react-virtual react-hook-form zod @hookform/resolvers openapi-fetch i18next react-i18next radix-ui class-variance-authority lucide-react; do
  jq -e --arg d "$dep" '.dependencies[$d]' "$app/package.json" >/dev/null || fail "Pile : $dep absente"
done
for dep in tailwindcss vitest @vitest/coverage-v8 @testing-library/react jsdom typescript eslint eslint-config-next prettier @playwright/test @axe-core/playwright shadcn; do
  jq -e --arg d "$dep" '(.devDependencies + .dependencies)[$d]' "$app/package.json" >/dev/null || fail "Pile : outil $dep absent"
done
for pkg in "$app" "$p/packages/api-client"; do
  bad="$(jq -r '[.dependencies // {}, .devDependencies // {}, .overrides // {}] | add | to_entries[] | select(.value | test("^[0-9]+\\.[0-9]+\\.[0-9]+$") | not) | .key' "$pkg/package.json")"
  [[ -z "$bad" ]] || fail "MNT-2 : version non figée dans ${pkg#"$p"/} : $bad"
  diff <(jq -S '[.dependencies, .devDependencies]' "$pkg/package.json") <(jq -S '.packages[""] | [.dependencies, .devDependencies]' "$pkg/package-lock.json") >/dev/null \
    || fail "MNT-2 : ${pkg#"$p"/}/package-lock.json ne correspond pas à package.json"
done
grep -qE '^NODE_IMAGE +:= node:[0-9.]+-[a-z-]+@sha256:[0-9a-f]{64}$' "$app/Makefile" || fail "MNT-2 : image Node non figée par empreinte"
yq -e '.updates[] | select(.package-ecosystem == "npm") | .directories | (contains(["/apps/*"]) and contains(["/packages/*"]))' "$p/.github/dependabot.yml" >/dev/null || fail "MNT-2 : Dependabot npm absent"
gq "output: 'export'" "$app/next.config.ts" || fail "Pile : Next.js n'est pas en export statique"
[[ -d "$app/app" && ! -d "$app/pages" ]] || fail "Pile : App Router absent"
gq -F "output: 'export'" "$p/.ai/rules/front.md" || fail "Pile : le mode de rendu n'est pas inscrit dans .ai/rules/front.md (règle tech-react.md)"
ok "bibliothèques de la pile présentes, versions exactes, verrouillages alignés, image Node par empreinte, Dependabot npm, App Router en export statique"

echo "═══ Révision de l'opérateur : shadcn/ui officiel sur Tailwind ═══"
[[ "$(jq -r '.aliases.ui' "$app/components.json")" == '@/ui/primitives' ]] || fail "shadcn : components.json ne vise pas ui/primitives"
[[ "$(jq -r '.tailwind.css' "$app/components.json")" == 'theme/global.css' ]] || fail "shadcn : components.json ne vise pas theme/global.css"
jq -e '.style | test("^radix-")' "$app/components.json" >/dev/null || fail "shadcn : style non fondé sur Radix"
for c in alert button card input label separator skeleton textarea; do [[ -f "$app/ui/primitives/$c.tsx" ]] || fail "shadcn : composant $c absent"; done
gq 'cva(' "$app/ui/primitives/button.tsx" && gq "from 'radix-ui'" "$app/ui/primitives/label.tsx" || fail "shadcn : composants d'une autre origine"
gq -E "@import ['\"]shadcn/tailwind.css['\"]" "$app/theme/global.css" && gq -E "@import ['\"]tailwindcss['\"]" "$app/theme/global.css" || fail "shadcn : feuille Tailwind de shadcn absente"
# Aucun écran ni composant ne dessine un bouton, un champ ou un libellé HTML à côté de la bibliothèque.
bad="$(grep -rlE '<(button|input|textarea|select|label)[ >/]' "$app/app" "$app/features" "$app/ui/common" "$app/ui/partials" | grep -v '\.test\.tsx$' || true)"
[[ -z "$bad" ]] || fail "shadcn : élément HTML employé à côté de la bibliothèque : $bad"
bad="$(grep -rlE "from ['\"](radix-ui|@radix-ui/)" "$app/app" "$app/features" "$app/ui/common" "$app/ui/partials" "$app/lib" || true)"
[[ -z "$bad" ]] || fail "shadcn : Radix importé hors de ui/primitives : $bad"
gq -F 'shadcn/ui' "$p/.ai/rules/tech-react.md" && gq -F ', imposé.' "$p/.ai/rules/tech-react.md" || fail "shadcn : la règle tech-react ne l'impose pas"
gq -F 'shadcn/ui ou Radix' "$p/.ai/rules/tech-react.md" && fail "shadcn : la règle propose encore un choix"
jq -e '(.cli | test("^[0-9]+\\.[0-9]+\\.[0-9]+$")) and (.components | length == 8) and ([.components[].sha256 | test("^[0-9a-f]{64}$")] | all)' "$app/scripts/shadcn.json" >/dev/null || fail "shadcn : version de l'outil ou empreintes absentes"
[[ "$(jq -r '.cli' "$app/scripts/shadcn.json")" == "$(jq -r '.devDependencies.shadcn // .dependencies.shadcn' "$app/package.json")" ]] || fail "shadcn : version de l'outil différente de package.json"
gq 'node scripts/check-shadcn.mjs' "$app/package.json" || fail "shadcn : contrôle de provenance absent de make lint"
ok "huit composants shadcn de provenance figée, Tailwind, aucun élément HTML concurrent, Radix dans ui/primitives seulement, règle qui l'impose"

echo "═══ Contenu minimal (§ 7), ARC-1, ARC-4 ═══"
want="$( (cd "$tpl" && find . -type f) | sed -e 's#^\./##' -e 's#\.jinja$##' | sort)"
got="$( (cd "$app" && find . -type f) | sed 's#^\./##' | sort)"
[[ "$got" == "$want" ]] || fail "ARC-1 : apps/web diffère du socle : $(diff <(echo "$want") <(echo "$got") | sed -n '1,5p')"
section="$(sed -n '/^## Structure des dossiers/,/^## /p' "$p/.ai/rules/tech-react.md")"
dirs() { (cd "$1" && find . -mindepth 1 -maxdepth 1 -type d | sed 's#^\./##' | sort | tr '\n' ' '); }
rule_dirs() { grep -oE "\`$1[a-z0-9]+/" <<<"$section" | sed -E "s#^\`$1##; s#/\$##" | sort -u | tr '\n' ' '; }
[[ "$(dirs "$app/lib")" == "$(rule_dirs 'lib/')" ]] || fail "ARC-1 : lib/ ($(dirs "$app/lib")) ≠ règle ($(rule_dirs 'lib/'))"
# ui/adapters/ n'existe que pour une bibliothèque tierce lourde : le socle n'en a pas.
[[ "$(dirs "$app/ui")" == "$(rule_dirs 'ui/' | sed 's/adapters //')" ]] || fail "ARC-1 : ui/ ($(dirs "$app/ui")) ≠ règle ($(rule_dirs 'ui/'))"
[[ "$(dirs "$app")" == "app e2e features lib scripts theme ui " ]] || fail "ARC-1 : dossiers de premier niveau : $(dirs "$app")"
for d in app e2e features scripts theme; do grep -qE "\`$d/" <<<"$section" || fail "ARC-1 : $d/ absent de la règle"; done
for f in "$app"/features/*; do
  for e in components hooks api.ts i18n.ts; do [[ -e "$f/$e" ]] || fail "ARC-1 : $(basename "$f") sans $e"; done
done
for f in app/layout.tsx app/providers.tsx 'app/(auth)/sign-in/page.tsx' 'app/(app)/layout.tsx' 'app/(app)/page.tsx' 'app/(app)/profile/page.tsx' \
  'app/(app)/notes/new/page.tsx' 'app/(app)/notes/edit/page.tsx' app/not-found.tsx \
  lib/auth/session.ts lib/api/client.ts lib/i18n/index.ts theme/global.css features/notes/noteSchema.ts \
  features/notes/noteSchema.test.ts features/notes/components/NoteList.test.tsx features/notes/components/NoteEditor.test.tsx \
  next.config.ts vitest.config.mts playwright.config.ts e2e/web.spec.ts scripts/csp.mjs; do
  [[ -f "$app/$f" ]] || fail "Contenu minimal : $f absent"
done
[[ -f "$p/packages/api-client/src/schema.ts" ]] || fail "Contenu minimal : client généré absent"
ok "rendu identique au socle, dossiers de lib/ et ui/ égaux à la règle, module notes complet et testé"

echo "═══ AUT-6, AUT-8 : session du back, aucun fournisseur dans le front ═══"
gq -rnE "localhost:8080|realms/app|OIDC_" "$app/lib" "$app/features" "$app/app" --include='*.ts' --include='*.tsx' --exclude='*.test.*' --exclude-dir=testing && fail "AUT-8 : fournisseur d'identité écrit dans le front"
gq -F "credentials: 'include'" "$app/lib/auth/session.ts" && gq -F "X-CSRF-Token" "$app/lib/auth/session.ts" || fail "AUT-6 : session sans cookie ni jeton CSRF"
gq -F 'PUBLIC_BASE_URL' "$app/next.config.ts" || fail "AUT-8 : adresse du back non lue de l'environnement"
# Une valeur posée dans l'environnement atteint aussi le conteneur Node (R1-2).
PUBLIC_BASE_URL=https://api.example.test make -n -C "$app" build NODE_IN_DOCKER=1 2>/dev/null | gq -F -- '-e PUBLIC_BASE_URL -e WEB_APP_URL' \
  || fail "configuration : PUBLIC_BASE_URL de l'environnement non transmise au conteneur Node"
ok "le front ne connaît que l'adresse du back ; cookie et jeton CSRF portés par lib/auth"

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
          apps/web/scripts/check-architecture.mjs | apps/web/scripts/check-shadcn.mjs | apps/web/eslint.config.mjs) continue ;;
          *) fail "SEC-8 : preuve par simple fichier, sans test ni contrôle nommé : $proof" ;;
        esac
      fi
      name="${proof#*::}"
      case "$file" in
        */Makefile) gq -E "^$name:" "$1/$file" || fail "SEC-8 : cible introuvable : $proof" ;;
        *) gq -F "$name" "$1/$file" || fail "SEC-8 : test introuvable : $proof" ;;
      esac
    done < <(grep -oE '`[^`]+`' <<<"$proofs" | tr -d '`')
  done < <(grep -E '^\| Web V' "$1/docs/security-baseline.md")
  echo "$n"
}
n_fr="$(check_front_baseline "$p" 'à la charge du projet')"
render en en commit_language=en
n_en="$(check_front_baseline "$tmp/en" "project's responsibility")"
[[ "$n_fr" == "$n_en" ]] || fail "SEC-8 : versions française ($n_fr) et anglaise ($n_en) différentes"
gq -F 'apps/mobile' "$p/docs/security-baseline.md" && fail "SEC-8 : le référentiel d'un front React cite apps/mobile"
gq -F '| MASVS-' "$p/docs/security-baseline.md" && fail "SEC-8 : un front web reçoit les contrôles MASVS du mobile"
# Témoin : une preuve ramenée à un simple fichier est refusée.
cp "$p/docs/security-baseline.md" "$tmp/baseline.md"
sed -i.bak -E 's#`apps/web/lib/auth/session.test.ts::sends the CSRF token on modifying requests only`#`apps/web/lib/auth/session.ts`#' "$p/docs/security-baseline.md"; rm -f "$p/docs/security-baseline.md.bak"
cmp -s "$tmp/baseline.md" "$p/docs/security-baseline.md" && fail "SEC-8 : témoin de preuve nue non planté"
(check_front_baseline "$p" 'à la charge du projet') >"$tmp/bare.log" 2>&1 && fail "SEC-8 : preuve par simple fichier acceptée"
gq -F 'preuve par simple fichier' "$tmp/bare.log" || { cat "$tmp/bare.log"; fail "SEC-8 : rouge pour une autre raison"; }
cp "$tmp/baseline.md" "$p/docs/security-baseline.md"
# Exigences ASVS de niveau 2 qui portent sur le navigateur ou sur l'application web
# elle-même : toutes présentes, avec ou sans back.
want_web="$(printf 'Web V%s\n' 1.14.6 2.1.1 3.1.1 3.2.3 3.3.1 4.2.2 5.1.5 5.2.4 5.3.3 5.3.6 7.4.1 8.2.1 8.2.2 8.2.3 8.3.1 9.1.1 12.6.1 14.2.1 14.2.3 14.4.3 14.4.6 14.4.7 14.5.3 | sort)"
render front-alone front-alone
for proj in "$p" "$tmp/en" "$tmp/front-alone"; do
  [[ "$(grep -oE '^\| Web V[0-9.]+' "$proj/docs/security-baseline.md" | cut -c3- | sort)" == "$want_web" ]] || fail "SEC-8 : exigences web manquantes ou en trop ($(basename "$proj"))"
done
gq 'Chacune des 259 exigences' "$p/docs/security-baseline.md" || fail "SEC-8 : introduction du back absente"
gq 'Chacune des 259 exigences' "$tmp/front-alone/docs/security-baseline.md" && fail "SEC-8 : un front seul annonce les 259 exigences du back"
ok "$n_fr lignes du front web : preuve existante ou « à la charge du projet », FR et EN ; aucun contrôle mobile"

echo "═══ MNT-3, MOD-1 : README et procédure ═══"
for s in '## Démarrer' '## Structure' '## Ajouter une feature' '## Variables' '## Déployer' "## Retirer l'exemple"; do gq -F "$s" "$app/README.md" || fail "MNT-3 : section « $s » absente"; done
gq -F '## Adding a feature' "$tmp/en/apps/web/README.md" || fail "D12 : README non rendu dans la langue du projet"
[[ "$(sed -n '/^## Ajouter une feature/,/^## Variables/p' "$app/README.md" | wc -l | tr -d ' ')" -le 60 ]] || fail "MOD-1 : procédure de plus d'une page"
for v in PUBLIC_BASE_URL WEB_APP_URL; do gq "^$v=" "$p/.env.example" && gq -F "\`$v\`" "$app/README.md" || fail "MNT-3 : $v non documentée"; done
# D13 : une commande du guide n'ajoute jamais de version flottante.
for readme in "$app/README.md" "$tmp/en/apps/web/README.md"; do
  floating="$(grep -oE '(npm install|npx shadcn@[^ ]+ add) [^`]+' "$readme" | tr ' ' '\n' | grep -E '^[a-z@][a-z0-9@/._-]*$' | grep -vE '^(npm|install|npx|add|--save-exact|-y)$' | grep -vE '^shadcn@[0-9]+\.[0-9]+\.[0-9]+$' | grep -vE '@[0-9]+\.[0-9]+\.[0-9]+$' | grep -vE '^[a-z-]+$' || true)"
  [[ -z "$floating" ]] || fail "D13 : le guide installe sans version exacte : $floating ($readme)"
  gq -E 'npx shadcn(@latest)? ' "$readme" && fail "D13 : le guide lance shadcn sans la version figée ($readme)"
done
ok "README en six sections (FR et EN), procédure d'une page, variables, versions exactes"

echo "═══ D2 : génération unique ═══"
repo="$tmp/repo"; mkdir "$repo"; cp "$repo_root/copier.yml" "$repo/"; cp -R "$repo_root/template" "$repo/template"
g() { git -C "$1" -c user.email=t@t -c user.name=t "${@:2}"; }
g "$repo" init -q; g "$repo" add -A; g "$repo" commit -qm v1; g "$repo" tag v999.0.0
copier copy --defaults --trust --data project_name=upd --data scope_profile=fullstack --data front_tech=react --data starter_code=true "$repo" "$tmp/upd" >/dev/null 2>&1 || fail "D2 : rendu en échec"
g "$tmp/upd" init -q; echo '// projet' >> "$tmp/upd/apps/web/next.config.ts"; rm "$tmp/upd/apps/web/playwright.config.ts"; g "$tmp/upd" add -A; g "$tmp/upd" commit -qm v1
echo '// v2' >> "$repo/template/apps/{% if front_tech == 'react' %}web{% endif %}/next.config.ts"; g "$repo" commit -qam v2; g "$repo" tag v999.0.1
(cd "$tmp/upd" && copier update --defaults --trust >"$tmp/upd.log" 2>&1) || { tail -20 "$tmp/upd.log"; fail "D2 : copier update en échec"; }
gq '// projet' "$tmp/upd/apps/web/next.config.ts" && ! gq '// v2' "$tmp/upd/apps/web/next.config.ts" || fail "D2 : code réécrit par copier update"
[[ ! -e "$tmp/upd/apps/web/playwright.config.ts" && -z "$(find "$tmp/upd" -name '*.rej')" ]] || fail "D2 : fichier recréé ou .rej"
ok "copier update : code modifié intact, fichier supprimé non recréé, aucun .rej"

echo "═══ remove-example : tout ou rien ═══"
render atom atom; aa="$tmp/atom/apps/web"; rm "$aa/lib/i18n/i18n.test.ts"
(cd "$aa" && node scripts/remove-example.mjs) >"$tmp/atom.log" 2>&1 && fail "remove-example : vert alors qu'un fichier à modifier manque"
[[ -d "$aa/features/notes" && -d "$aa/app/(app)/notes" ]] && gq 'example:begin' "$aa/app/providers.tsx" || fail "remove-example : un échec laisse l'exemple à moitié retiré"
ok "un fichier manquant arrête le retrait avant toute suppression"

if [[ "$live" != 1 ]]; then
  echo "  ⏭️  volet réel sauté (AIC_STARTER_LIVE=1, Docker, Node, Chromium de Playwright)"
  echo "✅ test-starter-react-web PASS (hors ligne)"; finished=1; exit 0
fi

# ─── Volet réel ───
for port in 3000 8000 8080; do
  node -e "const s=require('net').createServer();s.once('error',()=>process.exit(1));s.listen($port,'127.0.0.1',()=>s.close())" || fail "volet réel : port $port occupé"
done
free_port() { node -e "const s=require('net').createServer();s.listen(0,'127.0.0.1',()=>{console.log(s.address().port);s.close()})"; }
isolate() { # <projet>
  local port; port="$(free_port)"
  sed -e "s/^POSTGRES_PORT=.*/POSTGRES_PORT=$port/" -e "s/localhost:5432/localhost:$port/g" "$1/.env.example" > "$1/.env"
  printf 'COMPOSE_PROJECT_NAME=%s\n' "aic-react-$(basename "$1")-$$" >> "$1/.env"
  g "$1" init -q; g "$1" add -A; g "$1" commit -qm init; live_projects+=("$1")
}
isolate "$p"

echo "═══ QLT-1 : make check sur une paire Go × React neuve ═══"
make -C "$p" check >"$tmp/check.log" 2>&1 || { tail -40 "$tmp/check.log"; fail "QLT-1 : make check rouge sur un rendu neuf"; }
for line in 'check-architecture: ' 'check-shadcn: ' 'same fingerprint' 'found 0 vulnerabilities' 'VERDICT CTR-4 pass'; do gq -F "$line" "$tmp/check.log" || fail "QLT-1 : « $line » absent de make check"; done
make -C "$p" gen-client >"$tmp/gen.log" 2>&1 || { tail -5 "$tmp/gen.log"; fail "REU-2 : make gen-client en échec"; }
[[ -z "$(g "$p" status --porcelain)" ]] || { g "$p" status --short; fail "REU-2 : make check ou gen-client laisse une différence"; }
ok "make check vert (front, back, contrat, conformité), client régénéré sans différence"

echo "═══ Témoins : chaque contrôle détecte la faute plantée ═══"
restore() { g "$p" checkout -q -- apps/web; g "$p" clean -fdq -- apps/web/app apps/web/features apps/web/ui apps/web/lib apps/web/theme; }
witness() { # <exigence> <cible> <motif attendu> <fichier> <contenu>
  local rc=0
  mkdir -p "$(dirname "$app/$4")"; printf '%s\n' "$5" > "$app/$4"
  make -C "$app" "$2" >"$tmp/witness.log" 2>&1 || rc=$?
  restore
  [[ "$rc" -ne 0 ]] && gq -F "$3" "$tmp/witness.log" || { tail -15 "$tmp/witness.log"; fail "$1 : témoin non détecté ($4, rc=$rc)"; }
}
# Le contrôle d'architecture passe après tsc, ESLint et Prettier : il est lancé seul ici.
arch() { # <exigence> <motif> <fichier> <contenu>
  local rc=0
  mkdir -p "$(dirname "$app/$3")"; printf '%s\n' "$4" > "$app/$3"
  (cd "$app" && node scripts/check-architecture.mjs) >"$tmp/arch.log" 2>&1 || rc=$?
  restore
  [[ "$rc" -eq 1 ]] && gq -F "$2" "$tmp/arch.log" || { cat "$tmp/arch.log"; fail "$1 : témoin non détecté ($3, rc=$rc)"; }
}
(cd "$app" && npm ci --no-audit --no-fund >"$tmp/npmci.log" 2>&1) || { tail -5 "$tmp/npmci.log"; fail "dépendances locales non installées"; }
(cd "$app" && node scripts/check-architecture.mjs) >/dev/null || fail "ARC-2 : contrôle d'architecture rouge sans faute"
arch ARC-2 'a feature never imports another one' features/other/api.ts "import { listNotes } from '@/features/notes/api'; export const x = listNotes;"
arch ARC-2 'ui/ depends on ui/ and theme/ only' ui/common/Bad.tsx "import { useApi } from '@/lib/api/context'; export const y = useApi;"
arch ARC-2 'lib/ never depends on' lib/api/up.ts "import { notesTexts } from '@/features/notes/i18n'; export const n = notesTexts;"
arch ARC-2 'no network nor token in app/' 'app/(app)/bad/page.tsx' "import { useApi } from '@/lib/api/context'; export default useApi;"
arch ARC-2 'no network nor token in app/' 'app/(app)/raw/page.tsx' "import createClient from 'openapi-fetch'; export default createClient;"
arch ARC-2 'fetch() outside lib/api and lib/auth' 'app/(app)/fetch/page.tsx' "export default async function load() { return fetch('https://example.com/v1/me'); }"
arch ARC-2 'ui/ imports @tanstack/react-query' ui/partials/Q.tsx "import { useQuery } from '@tanstack/react-query'; export const q = useQuery;"
arch ARC-3 'mutable global state is forbidden' lib/api/state.ts "export let counter = 0;"
arch ARC-3 'assignment to globalThis' lib/api/state2.ts "export const s = () => { (globalThis as any).x = 1; globalThis.name = 'x'; };"
arch ARC-3 'mutates the module-level value' lib/api/shared.ts "export const shared = { user: '' }; export const set = (v: string) => { shared.user = v; };"
arch ARC-3 'mutates the module-level value' lib/api/shared2.ts "const seen = new Set<string>(); export const remember = (v: string) => seen.add(v);"
arch ARC-3 'single entry point' lib/api/second.tsx "import { QueryClient } from '@tanstack/react-query'; export const c = () => new QueryClient();"
arch ARC-2 'a feature never imports another one' features/notes/via.ts "export { getMe } from '@/features/notes/../account/api';"
arch ARC-3 'createSession imported outside' features/notes/renamed.ts "import { createSession as buildSession } from '@/lib/auth'; export const s = buildSession;"
arch ARC-3 'createSession reached outside' features/notes/space.ts "import * as auth from '@/lib/auth'; export const s = () => auth.createSession;"
arch ARC-3 'whole module lib/auth imported outside' features/notes/bracket.ts "import * as auth from '@/lib/auth'; export const s = () => auth['createSession'];"
arch ARC-3 'builder reached outside' lib/config/destructure.ts "import { api } from './api-holder'; const { createApiClient: make } = api; export const m = make;"
# R3-C4 : identité suivie par le vérificateur TypeScript, nom, alias ou réexportation.
mkdir -p "$app/lib/auth"; printf "export { createSession as buildWebSession } from './session';\n" > "$app/lib/auth/reexport.ts"
arch ARC-3 'createSession reached as buildWebSession' features/notes/reexported.ts "import { buildWebSession } from '@/lib/auth/reexport'; import type { AppConfig } from '@/lib/config'; export const b = (config: AppConfig) => buildWebSession({ config });"
arch ARC-3 'QueryClient invoked outside' features/notes/cache.ts "import { QueryClient as Cache } from '@tanstack/react-query'; export const c = () => new Cache();"
arch ARC-3 'QueryClient invoked outside' features/notes/cache-ns.ts "import * as Query from '@tanstack/react-query'; export const c = () => new Query.QueryClient();"
arch PRF-4 'virtualised' features/notes/components/L.tsx "export const L = (p: { a: string[] }) => <ul>{p.a.map((s) => <li key={s}>{s}</li>)}</ul>;"
arch PRF-4 'images are sized' features/notes/components/I.tsx "import Image from 'next/image'; export const I = () => <Image src='/x.png' alt='' />;"
arch PRF-4 '<img>' ui/common/Img.tsx "export const I = () => <img src='/x.png' alt='' width={1} height={1} />;"
arch PRF-4 'every icon imported' ui/common/Ic.tsx "import * as Icons from 'lucide-react'; export const I = Icons;"
arch UX-1 'use a translation key' features/notes/components/T.tsx "export const T = () => <div>Hello</div>;"
arch UX-1 'use a token of theme/' ui/common/R.tsx "export const R = () => <div style={{ backgroundColor: '#ff0000' }} />;"
arch UX-1 'colour of the palette' ui/common/P.tsx "export const P = () => <div className='bg-red-500' />;"
arch UX-1 'translation key built by concatenation' features/notes/components/K.tsx "export const K = (t: (k: string) => string, n: string) => t(\`form.\${n}\`);"
arch AUT-6 'localStorage' lib/auth/leak.ts "export const s = () => localStorage.getItem('t');"
arch AUT-6 'document.cookie' lib/api/cookie.ts "export const c = () => document.cookie;"
arch SEC-8 'ASVS V1.14.6' features/notes/components/F.tsx "export const F = () => <iframe src='https://example.com' />;"
arch SEC-8 'dangerouslySetInnerHTML' ui/common/H.tsx "export const H = (p: { h: string }) => <div dangerouslySetInnerHTML={{ __html: p.h }} />;"
arch SEC-8 'NEXT_PUBLIC_' lib/config/leak.ts "export const k = process.env.NEXT_PUBLIC_SECRET_KEY;"
arch SEC-8 'noopener noreferrer' ui/common/A.tsx "export const A = () => <a href='https://example.com' target='_blank'>x</a>;"
(cd "$app" && node scripts/check-shadcn.mjs --upstream) >"$tmp/up.log" 2>&1 || { cat "$tmp/up.log"; fail "shadcn : empreintes différentes du registre"; }
sed -i.bak 's/min-h-11/min-h-10/' "$app/ui/primitives/button.tsx"; rm -f "$app/ui/primitives/button.tsx.bak"
(cd "$app" && node scripts/check-shadcn.mjs) >"$tmp/re.log" 2>&1 && fail "shadcn : composant modifié non détecté"
g "$p" checkout -q -- apps/web
witness MNT-1 lint 'TS2322' lib/api/type.ts "export const wrong: number = 'text';"
witness MNT-1 lint 'no-console' lib/api/log.ts "console.log('x');"
witness SEC-8 lint 'no-eval' lib/api/dyn.ts "export const run = (code: string): unknown => eval(code);"
witness SEC-8 lint 'no-new-func' lib/api/dyn2.ts "export const run = new Function('return 1');"
witness UX-2 lint 'jsx-a11y/alt-text' ui/common/Alt.tsx "export const A = () => <img src='/x.png' />;"
witness MNT-1 lint 'Code style issues' lib/api/style.ts 'export const  badly = "formatted"'
sed -i.bak "s/thresholds: { lines: 80,/thresholds: { lines: 101,/" "$app/vitest.config.mts"; rm -f "$app/vitest.config.mts.bak"
make -C "$app" test >"$tmp/cov.log" 2>&1 && fail "QLT-2 : seuil de couverture non imposé"
gq -E 'Coverage for lines \([0-9.]+%\) does not meet global threshold \(101%\)' "$tmp/cov.log" || { tail -5 "$tmp/cov.log"; fail "QLT-2 : make test rouge pour une autre raison"; }
g "$p" checkout -q -- apps/web
# QLT-2 porte sur la logique métier et sur la session, chacune à part : de la
# logique non testée dans l'une est refusée même quand le total reste au-dessus.
uncovered() { printf 'export function unused(v: number): number {\n  let n = v;\n'; for i in $(seq "$1"); do printf '  n += %s;\n' "$i"; done; printf '  return n;\n}\n'; }
witness QLT-2 test 'does not meet "lib/auth/**" threshold (80%)' lib/auth/unused.ts "$(uncovered 60)"
gq 'does not meet global threshold' "$tmp/witness.log" && fail "QLT-2 : témoin de session trop gros, le total échoue aussi"
witness QLT-2 test 'does not meet "features/**" threshold (80%)' features/notes/unused.ts "$(uncovered 60)"
gq 'does not meet global threshold' "$tmp/witness.log" && fail "QLT-2 : témoin métier trop gros, le total échoue aussi"
# MNT-2 : chaque octet compte ; deux constructions différentes sont refusées.
fp="$(cd "$app" && node scripts/bundle-size.mjs out --fingerprint)"; cp -R "$app/out" "$tmp/outmut"
js="$(find "$tmp/outmut/_next/static" -name '*.js' | sed -n 1p)"; printf '\n' >> "$js"
[[ "$(cd "$app" && node scripts/bundle-size.mjs "$tmp/outmut" --fingerprint)" != "$fp" ]] || fail "MNT-2 : octet modifié non détecté"
sed -i.bak "s/generateBuildId: () => BUILD_ID/generateBuildId: () => String(Date.now())/" "$app/next.config.ts"; rm -f "$app/next.config.ts.bak"
gq 'Date.now()' "$app/next.config.ts" || fail "MNT-2 : témoin de construction non reproductible non planté"
make -C "$app" build >"$tmp/norepro.log" 2>&1 && fail "MNT-2 : deux constructions différentes acceptées"
gq 'the build is not reproducible' "$tmp/norepro.log" || { tail -5 "$tmp/norepro.log"; fail "MNT-2 : rouge pour une autre raison"; }
g "$p" checkout -q -- apps/web; make -C "$app" build >"$tmp/rebuild.log" 2>&1 || { tail -5 "$tmp/rebuild.log"; fail "MNT-2 : construction rouge"; }
# Ajout d'un composant shadcn par la procédure du README : provenance verte, puis
# make lint vert une fois ses dépendances installées à version exacte.
(cd "$app" && node scripts/check-shadcn.mjs --add badge && node scripts/check-shadcn.mjs) >"$tmp/add.log" 2>&1 || { cat "$tmp/add.log"; fail "shadcn : procédure d'ajout en échec"; }
make -C "$app" lint >"$tmp/add-lint.log" 2>&1 || { tail -15 "$tmp/add-lint.log"; fail "shadcn : composant ajouté, make lint rouge"; }
g "$p" checkout -q -- apps/web; g "$p" clean -fdq -- apps/web/ui
jq 'map_values(. * 0.8 | floor)' "$app/scripts/bundle-reference.json" > "$tmp/ref.json"; cp "$tmp/ref.json" "$app/scripts/bundle-reference.json"
(cd "$app" && node scripts/bundle-size.mjs out) >"$tmp/size.log" 2>&1 && fail "PRF-4 : +25 % non détecté"
gq 'exceeds +20 %' "$tmp/size.log" || { cat "$tmp/size.log"; fail "PRF-4 : rouge pour une autre raison"; }
make -C "$app" bundle-reference >"$tmp/newref.log" 2>&1 || { tail -5 "$tmp/newref.log"; fail "PRF-4 : make bundle-reference bloquée par l'ancienne référence"; }
(cd "$app" && node scripts/bundle-size.mjs out) >/dev/null || fail "PRF-4 : référence non enregistrée"
g "$p" checkout -q -- apps/web
# PRF-4 : chaque écran a son propre morceau de code, chargé à la demande ; un écran
# regroupé dans le code commun est refusé.
rm -rf "$tmp/outgrouped"; cp -R "$app/out" "$tmp/outgrouped"; cp "$tmp/outgrouped/sign-in/index.html" "$tmp/outgrouped/profile/index.html"
(cd "$app" && node scripts/bundle-size.mjs "$tmp/outgrouped") >"$tmp/grouped.log" 2>&1 && fail "PRF-4 : écran sans code propre accepté"
gq 'profile' "$tmp/grouped.log" && gq 'not loaded on demand' "$tmp/grouped.log" || { cat "$tmp/grouped.log"; fail "PRF-4 : écran regroupé non nommé"; }
# ASVS V14.4.3 : une page dont un script en ligne n'est pas dans sa politique est refusée.
rm -rf "$tmp/outcsp"; cp -R "$app/out" "$tmp/outcsp"; perl -0pi -e "s/'sha256-[^']+'//" "$tmp/outcsp/profile/index.html"
(cd "$app" && node scripts/csp.mjs "$tmp/outcsp" --check) >"$tmp/csp.log" 2>&1 && fail "SEC-8 : politique incomplète acceptée"
gq 'without their hash' "$tmp/csp.log" || { cat "$tmp/csp.log"; fail "SEC-8 : rouge pour une autre raison"; }
(cd "$app" && npm install --package-lock-only --ignore-scripts --save-exact minimist@1.2.5 >/dev/null 2>&1) || fail "SEC-6 : témoin non installé"
make -C "$app" audit >"$tmp/audit.log" 2>&1 && fail "SEC-6 : dépendance vulnérable non détectée"
gq minimist "$tmp/audit.log" || { tail -5 "$tmp/audit.log"; fail "SEC-6 : rouge pour une autre raison"; }
g "$p" checkout -q -- apps/web
scan() { local d="$tmp/scan"; rm -rf "$d"; mkdir "$d"; (cd "$p" && git ls-files -z | xargs -0 -I{} sh -c 'mkdir -p "$2/$(dirname "$1")" && cp "$1" "$2/$1"' _ {} "$d"); docker run --rm -v "$d:/repo:ro" zricethezav/gitleaks:v8.30.1 dir /repo --no-banner --redact >"$tmp/gitleaks.log" 2>&1; }
scan || { cat "$tmp/gitleaks.log"; fail "SEC-5 : secret signalé dans le rendu"; }
printf "export const t = 'ghp_%s';\n" "$(printf 'aB3dE5gH7jK9mN1pQ3sT5vW7yZ9bC1dF3hJ5')" > "$app/lib/api/secret.ts"; g "$p" add -A
scan && fail "SEC-5 : secret planté non détecté"
g "$p" reset -q --hard
ok "témoins rouges : frontières, point d'entrée, globales, état de module, listes, images, icônes, textes, clés de traduction, couleurs, stockage, cookie, contenu embarqué, HTML, variables publiques, liens, provenance, typage, analyse, accessibilité, format, couverture (totale, métier, session), reproductibilité, taille, découpage, politique de sécurité du contenu, vulnérabilité, secret"

echo "═══ Configuration de construction : adresse de l'environnement, prévisualisation ═══"
# R1-2 : la construction en conteneur embarque l'adresse donnée par l'environnement.
PUBLIC_BASE_URL=https://api.example.test make -C "$app" build NODE_IN_DOCKER=1 >"$tmp/envbuild.log" 2>&1 || { tail -15 "$tmp/envbuild.log"; fail "configuration : construction en conteneur rouge"; }
gq -rF 'https://api.example.test' "$app/out/_next/static" && gq -F "connect-src 'self' https://api.example.test" "$app/out/index.html" \
  || fail "configuration : l'adresse de l'environnement n'est pas celle de la construction en conteneur"
# R1-6 : la prévisualisation en conteneur sert out/ tel quel et répond sur le poste.
make -C "$app" preview NODE_IN_DOCKER=1 >"$tmp/preview.log" 2>&1 & preview=$!; pids+=("$preview")
for _ in $(seq 1 60); do curl -sf http://localhost:3000/sign-in/ >/dev/null 2>&1 && break; sleep 1; done
curl -sf http://localhost:3000/sign-in/ | gq -F 'https://api.example.test' || { cat "$tmp/preview.log"; fail "make preview : la construction n'est pas servie sur le poste"; }
docker ps -q --filter "volume=$(volume_prefix "$p")-web-node-modules" | while read -r c; do docker stop "$c" >/dev/null 2>&1 || true; done
kill "$preview" 2>/dev/null || true; stop_port 3000
for _ in $(seq 1 30); do [[ -n "$(listeners 3000)" ]] || break; sleep 1; done
foreign="$(find "$app" -name node_modules -prune -o ! -user "$(id -un)" -print | sed -n 1p)"
[[ -z "$foreign" ]] || fail "conteneur Node : des fichiers n'appartiennent pas à l'utilisateur ($foreign)"
ok "construction en conteneur avec l'adresse de l'environnement ; prévisualisation servie sur le poste sans reconstruction"

echo "═══ make dev : services, back et front ═══"
make -C "$p" dev >"$tmp/dev.log" 2>&1 & dev=$!; pids+=("$dev")
for _ in $(seq 1 120); do curl -sf http://localhost:8000/readyz >/dev/null 2>&1 && curl -sf http://localhost:3000/ >/dev/null 2>&1 && break; kill -0 "$dev" 2>/dev/null || break; sleep 3; done
curl -sf http://localhost:8000/readyz >/dev/null && curl -s http://localhost:3000/ | gq -i '<html' || { tail -30 "$tmp/dev.log"; fail "make dev : back ou application injoignable"; }
pkill -TERM -P "$dev" 2>/dev/null || true; kill "$dev" 2>/dev/null || true; stop_port 8000; stop_port 3000
docker ps -q --filter "volume=$(volume_prefix "$p")-web-node-modules" | while read -r c; do docker stop "$c" >/dev/null 2>&1 || true; done
for _ in $(seq 1 30); do [[ -n "$(listeners 3000)$(listeners 8000)" ]] || break; sleep 1; done
ok "make dev : back prêt sur 8000, application servie sur 3000"

echo "═══ CTR-5, AUT-6, UX-2, PRV-1 : scénario web contre le back Go et Keycloak ═══"
make -C "$p" infra-up >"$tmp/infra.log" 2>&1 || { tail -5 "$tmp/infra.log"; fail "services locaux non prêts"; }
make -C "$p/apps/api" dev >"$tmp/api.log" 2>&1 & api=$!; pids+=("$api")
for _ in $(seq 1 60); do curl -sf http://localhost:8000/readyz >/dev/null 2>&1 && break; sleep 2; done
make -C "$app" e2e >"$tmp/e2e.log" 2>&1 || { tail -40 "$tmp/e2e.log"; fail "CTR-5 : scénario en échec"; }
gq '2 passed' "$tmp/e2e.log" || { tail -10 "$tmp/e2e.log"; fail "CTR-5 : un scénario n'a pas tourné"; }
gq -E 'alice|dev-only|access_token|refresh_token' "$tmp/e2e.log" && fail "PRV-1 : donnée personnelle ou jeton dans les journaux du front"
# PRV-1 : bob a supprimé son compte pendant une lecture ; seule alice reste en base.
left="$(docker compose -p "$(make -s -C "$p" compose-project)" --env-file "$p/.env" -f "$p/infra/compose.yaml" exec -T postgres psql -U app -d app -tAc 'select count(*) from users' | tr -d '[:space:]')"
[[ "$left" == 1 ]] || fail "PRV-1 : $left comptes en base au lieu d'un seul, le compte supprimé a été recréé"
ok "web (clavier, axe clair et sombre, cibles, cookie, CSRF, aucun jeton) ; journaux propres ; compte supprimé non recréé"
pkill -TERM -P "$api" 2>/dev/null || true; kill "$api" 2>/dev/null || true; stop_port 8000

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
(cd "$app" && perl -0pi -e "s#// example:begin\nimport \{ notesTexts#import { tasksTexts } from '\@/features/tasks/i18n';\n// example:begin\nimport { notesTexts#; s#    // example:begin\n    notes: notesTexts#    tasks: tasksTexts,\n    // example:begin\n    notes: notesTexts#" app/providers.tsx \
  && perl -0pi -e "s#// example:begin\nimport \{ notesTexts#import { tasksTexts } from '\@/features/tasks/i18n';\n// example:begin\nimport { notesTexts#; s#      // example:begin\n      notes: notesTexts#      tasks: tasksTexts,\n      // example:begin\n      notes: notesTexts#" lib/testing/render.tsx \
  && mkdir -p 'app/(app)/tasks/new' 'app/(app)/tasks/edit' \
  && sed -e 's/notes/tasks/g; s/Notes/Tasks/g; s/note/task/g; s/Note/Task/g' 'app/(app)/notes/new/page.tsx' > 'app/(app)/tasks/new/page.tsx' \
  && sed -e 's/notes/tasks/g; s/Notes/Tasks/g; s/note/task/g; s/Note/Task/g' 'app/(app)/notes/edit/page.tsx' > 'app/(app)/tasks/edit/page.tsx' \
  && printf "%s\n" "import { TaskList } from '@/features/tasks/components/TaskList';" "" "export default function TasksPage() {" "  return <TaskList editHref=\"/tasks/edit/\" newHref=\"/tasks/new/\" />;" "}" > 'app/(app)/tasks/page.tsx' \
  && npx prettier --write --log-level warn app lib features)
make -C "$app" lint >"$tmp/mod1.log" 2>&1 || { tail -25 "$tmp/mod1.log"; fail "MOD-1 : lint rouge après la procédure"; }
make -C "$app" test >"$tmp/mod1t.log" 2>&1 || { tail -40 "$tmp/mod1t.log"; fail "MOD-1 : tests rouges après la procédure"; }
gq -F 'tasks has the same keys in French and English' "$tmp/mod1t.log" || (cd "$app" && npx vitest run lib/i18n --reporter=verbose 2>&1) | gq -F 'tasks has the same keys' \
  || fail "MOD-1 : les textes de la feature ajoutée ne sont pas contrôlés"
make -C "$app" build >"$tmp/mod1b.log" 2>&1 || { tail -20 "$tmp/mod1b.log"; fail "MOD-1 : construction rouge après la procédure (liste, création, édition)"; }
g "$p" reset -q --hard; g "$p" clean -fdq -- apps/web/app apps/web/features
ok "feature ajoutée en copiant notes (liste, création, édition) : lint, frontières, tests, contrôle des textes et construction verts"

echo "═══ remove-example sur une paire neuve ═══"
render pair2 pair2 back_tech=go; isolate "$tmp/pair2"; p="$tmp/pair2"; app="$p/apps/web"
make -C "$p" remove-example >"$tmp/rm.log" 2>&1 || { tail -20 "$tmp/rm.log"; g "$p" status --short | sed -n '1,20p'; fail "remove-example en échec"; }
gq -rE "features/notes|notesTexts" "$app/app" "$app/lib" "$app/e2e" && fail "remove-example : l'exemple reste cité"
gq '/v1/notes' "$p/packages/api-client/src/schema.ts" && fail "remove-example : client non régénéré"
check_front_baseline "$p" 'à la charge du projet' >/dev/null
make -C "$p" check >"$tmp/check2.log" 2>&1 || { tail -40 "$tmp/check2.log"; fail "remove-example : make check rouge"; }
gq -F 'profile core' "$tmp/check2.log" || fail "remove-example : profil core non déduit"
ok "exemple retiré (front, back, contrat, client, référentiel), make check vert en profil core"

echo "═══ Front seul : contrat sans back, client, make check, retrait de l'exemple ═══"
fa="$tmp/front-alone"; isolate "$fa"
[[ -f "$fa/apps/api/openapi.yaml" && ! -f "$fa/apps/api/Makefile" && -f "$fa/packages/api-client/src/schema.ts" ]] || fail "front seul : contrat ou client absent"
make -C "$fa" gen-client >"$tmp/fa-gen.log" 2>&1 || { tail -5 "$tmp/fa-gen.log"; fail "front seul : make gen-client rouge"; }
[[ -z "$(g "$fa" status --porcelain)" ]] || { g "$fa" status --short; fail "front seul : make gen-client laisse une différence"; }
make -C "$fa" check >"$tmp/fa-check.log" 2>&1 || { tail -40 "$tmp/fa-check.log"; fail "front seul : make check rouge"; }
make -C "$fa" remove-example >"$tmp/fa-rm.log" 2>&1 || { tail -20 "$tmp/fa-rm.log"; fail "front seul : remove-example en échec"; }
gq '/v1/notes' "$fa/apps/api/openapi.yaml" && fail "front seul : notes reste au contrat"
make -C "$fa" check >"$tmp/fa-check2.log" 2>&1 || { tail -40 "$tmp/fa-check2.log"; fail "front seul : make check rouge après remove-example"; }
ok "front seul : contrat et client présents, gen-client sans différence, make check vert avant et après le retrait de l'exemple"
echo "✅ test-starter-react-web PASS (volet réel compris)"
finished=1
