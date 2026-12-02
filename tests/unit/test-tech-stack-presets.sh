#!/bin/bash
# test-tech-stack-presets.sh — core/tech-stack-presets.
#
# Verrouille trois contrats :
#  1. Socle commun : tout preset `template/.ai/rules/tech-*.md.jinja` porte les
#     mêmes dix sections, dans le même ordre, et renvoie au protocole
#     d'authentification `stack-auth.md`. Un nouveau preset qui oublie un axe
#     (sécurité, modularité, performance, quality gate...) fait échouer ce test.
#  2. Une techno par scope : `back_tech` × `front_tech` rendent exactement les
#     fichiers attendus.
#  3. Compatibilité : une réponse `tech_profile` existante garde ses règles, à la
#     création comme après `copier update` depuis v1.20.0. Les trois comportements
#     de Copier sur lesquels repose ce montage (voir copier.yml) sont rejoués ici.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "✗ $1"; exit 1; }

# ─── 1. Socle commun des presets ───
sections=(
  "## Stack déclarée" "## Architecture" "## Structure des dossiers" "## Modularité"
  "## Réutilisabilité" "## Maintenabilité" "## Sécurité" "## Performance"
  "## Interdits explicites" "## Quality gate"
)
presets=0
for f in "$repo_root"/template/.ai/rules/tech-*.md.jinja; do
  presets=$((presets + 1))
  name="$(basename "$f")"
  last=0
  for section in "${sections[@]}"; do
    line="$(grep -nxF "$section" "$f" | head -1 | cut -d: -f1 || true)"
    [[ -n "$line" ]] || fail "$name : section « $section » absente"
    [[ "$line" -gt "$last" ]] || fail "$name : section « $section » hors de l'ordre du socle"
    last="$line"
  done
  for sub in "### Commandes bloquantes" "### Seuil de tests minimum" "### Documentation à mettre à jour"; do
    grep -qxF "$sub" "$f" || fail "$name : sous-section « $sub » absente du quality gate"
  done
  grep -qF '.ai/rules/stack-auth.md' "$f" || fail "$name : aucun renvoi au protocole stack-auth.md"
  grep -qF '.ai/rules/utility-reuse.md' "$f" || fail "$name : aucun renvoi à utility-reuse.md"
done
[[ "$presets" -ge 6 ]] || fail "moins de six presets tech trouvés ($presets)"

auth="$repo_root/template/.ai/rules/stack-auth.md.jinja"
for section in "## Protocole commun" "## Obligations du back" "## Obligations du front" \
  "## Interdits explicites" "## Quality gate"; do
  grep -qxF "$section" "$auth" || fail "stack-auth : section « $section » absente"
done
echo "  ✓ socle commun : $presets presets, dix sections ordonnées, renvois stack-auth et utility-reuse"

if ! command -v copier >/dev/null 2>&1; then
  echo "⏭️  test-tech-stack-presets : volets rendu ignorés (copier absent)"
  exit 0
fi

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-tech-presets.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

src="$tmp/src"
mkdir -p "$src"
cp "$repo_root/copier.yml" "$src/copier.yml"
cp -R "$repo_root/template" "$src/template"

# render <nom> <scope_profile> [clé=valeur...]
render() {
  local name="$1" scope="$2"; shift 2
  local data=() kv
  for kv in "$@"; do data+=(--data "$kv"); done
  copier copy --defaults --trust \
    --data project_name="tech-$name" --data scope_profile="$scope" \
    ${data[@]+"${data[@]}"} "$src" "$tmp/$name" >"$tmp/$name.log" 2>&1 \
    || { sed -n '1,30p' "$tmp/$name.log"; fail "$name : rendu copier échoué"; }
}
has() { [[ -e "$tmp/$1/$2" ]] || fail "$1 : $2 absent"; }
hasnt() { [[ ! -e "$tmp/$1/$2" ]] || fail "$1 : $2 ne devrait pas être rendu"; }
answer() { grep -E "^$2:" "$tmp/$1/.copier-answers.yml" | sed 's/^[^:]*: *//' || true; }
expect_answer() {
  local got; got="$(answer "$1" "$2")"
  [[ "$got" == "$3" ]] || fail "$1 : réponse $2 = '${got:-<absente>}', attendu '${3:-<absente>}'"
}
indexed() { grep -qF "$2" "$tmp/$1/.ai/index.md" || fail "$1 : .ai/index.md ne référence pas $2"; }
# Toute règle `.ai/rules/*.md` citée par un preset ou un contrat rendu doit exister
# dans ce rendu, et aucun chemin de fiche ne doit perdre sa racine documentaire.
refs_exist() {
  local f ref
  for f in "$tmp/$1"/.ai/rules/tech-*.md "$tmp/$1"/.ai/rules/stack-auth.md; do
    [[ -f "$f" ]] || continue
    grep -q '{[{%]' "$f" && fail "$1 : Jinja non rendu dans $(basename "$f")"
    while IFS= read -r ref; do
      [[ -f "$tmp/$1/$ref" ]] || fail "$1 : $(basename "$f") cite $ref, absent du rendu"
    done < <(grep -oE '\.ai/rules/[a-z-]+\.md' "$f" | sort -u)
    grep -qE '`features/(security|<scope>)/' "$f" && fail "$1 : $(basename "$f") cite un chemin de fiche sans racine documentaire"
  done
  return 0
}

# rules_are <rendu> [fichier...] : comparaison exhaustive des règles tech rendues
# (tech-*.md, stack-*.md) avec la liste attendue. Complète les `hasnt` : un preset
# rendu à tort pour une autre techno, Python compris, fait échouer le rendu concerné.
rules_are() {
  local n="$1"; shift
  local got want
  got="$(ls "$tmp/$n/.ai/rules" 2>/dev/null | grep -E '^(tech|stack)-.*\.md$' | sort | tr '
' ' ' || true)"
  want="$(printf '%s
' "$@" | sed '/^$/d' | sort | tr '
' ' ')"
  [[ "$got" == "$want" ]] || fail "$n : règles tech rendues « ${got% } », attendues « ${want% } »"
}

# ─── 2. Une techno par scope ───
render go-expo fullstack back_tech=go front_tech=expo
for f in tech-go.md tech-expo.md stack-auth.md; do has go-expo ".ai/rules/$f"; indexed go-expo "$f"; done
for f in tech-flutter.md tech-dotnet.md tech-react.md stack-fullstack-dotnet-react.md; do hasnt go-expo ".ai/rules/$f"; done
has go-expo docs/design-system-registry.md
expect_answer go-expo back_tech go
expect_answer go-expo front_tech expo
expect_answer go-expo tech_profile ""
grep -q '{[{%]' "$tmp/go-expo/.ai/rules/tech-go.md" "$tmp/go-expo/.ai/rules/tech-expo.md" \
  "$tmp/go-expo/.ai/rules/stack-auth.md" && fail "go-expo : Jinja non rendu dans une règle"

render dotnet-react fullstack back_tech=dotnet front_tech=react
for f in tech-dotnet.md tech-react.md stack-fullstack-dotnet-react.md stack-auth.md; do
  has dotnet-react ".ai/rules/$f"; indexed dotnet-react "$f"
done
for f in tech-flutter.md tech-go.md tech-expo.md; do hasnt dotnet-react ".ai/rules/$f"; done
has dotnet-react docs/design-system-registry.md
has dotnet-react docs/atomic-design-map.md
# Format d'erreur unique : le contrat de paire reprend celui de stack-auth.md
# (problem+json : type, title, status, code ; detail et errors facultatifs) et
# n'en définit aucun autre (constat de la revue Codex du 2026-11-26).
da_auth="$tmp/dotnet-react/.ai/rules/stack-auth.md"
da_pair="$tmp/dotnet-react/.ai/rules/stack-fullstack-dotnet-react.md"
for field in '`type`' '`title`' '`status`' '`code`' '`detail`' '`errors`' 'application/problem+json'; do
  grep -qF "$field" "$da_auth" || fail "dotnet-react : stack-auth.md ne définit pas $field dans le format d'erreur"
  grep -qF "$field" "$da_pair" || fail "dotnet-react : le contrat .NET–React ne reprend pas $field du format d'erreur"
done
grep -qF '`message`' "$da_pair" && fail "dotnet-react : le contrat .NET–React garde un champ d'erreur « message » concurrent"
grep -qF '`details`' "$da_pair" && fail "dotnet-react : le contrat .NET–React garde un champ d'erreur « details » concurrent"

render go-react fullstack back_tech=go front_tech=react
has go-react .ai/rules/tech-go.md
has go-react .ai/rules/tech-react.md
hasnt go-react .ai/rules/stack-fullstack-dotnet-react.md

render back-go backend back_tech=go
has back-go .ai/rules/tech-go.md
has back-go .ai/rules/stack-auth.md
for f in tech-flutter.md tech-expo.md tech-react.md tech-dotnet.md; do hasnt back-go ".ai/rules/$f"; done
hasnt back-go docs/design-system-registry.md
expect_answer back-go front_tech ""

render none minimal
for f in tech-flutter.md tech-go.md tech-expo.md tech-dotnet.md tech-react.md stack-auth.md stack-fullstack-dotnet-react.md; do
  hasnt none ".ai/rules/$f"
done
grep -q 'Règles tech à la demande' "$tmp/none/.ai/index.md" \
  && fail "none : .ai/index.md annonce des règles tech sans techno choisie"
for key in tech_profile back_tech front_tech; do expect_answer none "$key" ""; done

# Question sautée par le profil mais valeur fournie : elle doit être stockée,
# sinon l'update suivant la perdrait.
render minimal-expo minimal front_tech=expo
has minimal-expo .ai/rules/tech-expo.md
expect_answer minimal-expo front_tech expo
# Preset rendu sans son scope : les règles citées doivent quand même exister.
render custom-go custom back_tech=go
has custom-go .ai/rules/tech-go.md
hasnt custom-go .ai/rules/back.md
grep -qF '.ai/rules/core.md' "$tmp/custom-go/.ai/rules/tech-go.md" \
  || fail "custom-go : tech-go.md ne retombe pas sur core.md sans scope back"
grep -qF '.docs/features/<scope>/<id>.md' "$tmp/custom-go/.ai/rules/stack-auth.md" \
  || fail "custom-go : stack-auth.md sans chemin de fiche enraciné"
grep -qF '.docs/features/security/<id>.md' "$tmp/go-expo/.ai/rules/stack-auth.md" \
  || fail "go-expo : stack-auth.md ne cite pas la fiche security enracinée"
# Python (core/tech-python-preset) : une valeur de back_tech de plus, mêmes règles
# de rendu que Go. Back seul, paires avec react et expo, front explicitement
# absent, valeur forcée sur question sautée, preset rendu sans le scope back.
render back-python backend back_tech=python
for f in tech-python.md stack-auth.md; do has back-python ".ai/rules/$f"; indexed back-python "$f"; done
for f in tech-flutter.md tech-go.md tech-dotnet.md tech-expo.md tech-react.md stack-fullstack-dotnet-react.md; do hasnt back-python ".ai/rules/$f"; done
hasnt back-python docs/design-system-registry.md
expect_answer back-python back_tech python
expect_answer back-python front_tech ""
expect_answer back-python tech_profile ""

render python-react fullstack back_tech=python front_tech=react
for f in tech-python.md tech-react.md stack-auth.md; do has python-react ".ai/rules/$f"; indexed python-react "$f"; done
for f in tech-flutter.md tech-go.md tech-dotnet.md tech-expo.md stack-fullstack-dotnet-react.md; do hasnt python-react ".ai/rules/$f"; done
has python-react docs/design-system-registry.md

render python-expo fullstack back_tech=python front_tech=expo
for f in tech-python.md tech-expo.md stack-auth.md; do has python-expo ".ai/rules/$f"; indexed python-expo "$f"; done
for f in tech-flutter.md tech-go.md tech-dotnet.md tech-react.md stack-fullstack-dotnet-react.md; do hasnt python-expo ".ai/rules/$f"; done
has python-expo docs/design-system-registry.md
expect_answer python-expo back_tech python
expect_answer python-expo front_tech expo

render python-nofront fullstack back_tech=python front_tech=none
has python-nofront .ai/rules/tech-python.md
for f in tech-flutter.md tech-react.md tech-expo.md tech-go.md tech-dotnet.md; do hasnt python-nofront ".ai/rules/$f"; done
hasnt python-nofront docs/design-system-registry.md
expect_answer python-nofront front_tech none

# Question sautée par le profil, valeur fournie : stockée, sinon l'update la perd.
render minimal-python minimal back_tech=python
has minimal-python .ai/rules/tech-python.md
expect_answer minimal-python back_tech python
# Preset rendu sans son scope : repli des chemins sur core.md, comme tech-go.
render custom-python custom back_tech=python
has custom-python .ai/rules/tech-python.md
hasnt custom-python .ai/rules/back.md
grep -qF '.ai/rules/core.md' "$tmp/custom-python/.ai/rules/tech-python.md" \
  || fail "custom-python : tech-python.md ne retombe pas sur core.md sans scope back"
grep -qF '.ai/rules/back.md' "$tmp/back-python/.ai/rules/tech-python.md" \
  || fail "back-python : tech-python.md ne renvoie pas à back.md avec le scope back"
# La valeur explicite l'emporte sur l'ancien tech_profile.
render legacy-python fullstack tech_profile=fullstack-dotnet-react back_tech=python
has legacy-python .ai/rules/tech-python.md
hasnt legacy-python .ai/rules/tech-dotnet.md
has legacy-python .ai/rules/tech-react.md

# Contenu du preset (PRE-6) : la pile du cahier (§ 7) et les commandes bloquantes
# exécutables par le futur socle, et le format d'erreur unique de stack-auth.md.
py="$tmp/back-python/.ai/rules/tech-python.md"
for term in FastAPI 'Pydantic v2' 'SQLAlchemy 2' asyncpg Alembic pytest 'mypy --strict' uv pip-audit \
  'ruff format --check' 'ruff check' 'uv lock --check' 'application/problem+json'; do
  grep -qF -- "$term" "$py" || fail "back-python : tech-python.md ne cite pas « $term »"
done
for term in '`message`' '`details`'; do
  grep -qF -- "$term" "$py" && fail "back-python : tech-python.md définit un champ d'erreur concurrent $term"
done
# Accès aux données (PRE-6) : SQLAlchemy et `asyncpg` direct sont tous deux admis ;
# chaque section qui suppose l'un des deux porte donc sa déclinaison pour l'autre,
# dont les migrations et leur vérification (`alembic check` exige des métadonnées
# SQLAlchemy). Une règle qui n'existerait que pour SQLAlchemy fait échouer ici.
py_section() { awk -v h="$1" '$0 == h { f = 1; next } /^##+ / { if (f) exit } f' "$py"; }
for h in "## Architecture" "## Structure des dossiers" "## Modularité" "## Sécurité" "## Performance" \
  "## Interdits explicites" "### Commandes bloquantes" "### Seuil de tests minimum"; do
  py_section "$h" | grep -qF '`asyncpg` direct' \
    || fail "back-python : « $h » ne décline pas la règle pour l'accès asyncpg direct"
done
py_gate="$(py_section "### Commandes bloquantes")"
py_min="$(py_section "### Seuil de tests minimum")"
# Commandes complètes, ordre compris : sans la remontée après la descente, ou avec
# --omit à la place de --include, la vérification ne prouve plus rien.
printf '%s\n' "$py_gate" | grep -F '`asyncpg` direct' | grep -qF '`alembic downgrade base` puis `alembic upgrade head`' \
  || fail "back-python : aucun aller-retour downgrade base puis upgrade head pour asyncpg direct"
printf '%s\n' "$py_gate" | grep -F '`asyncpg` direct' | grep -qF 'sans `alembic check`' \
  || fail "back-python : le preset ne dit pas que alembic check est exclu avec asyncpg direct"
printf '%s\n' "$py_min" | grep -F '`asyncpg` direct' | grep -qF 'lecture simple comprise' \
  || fail "back-python : asyncpg direct sans test d'intégration de chaque requête"
# Couverture : 80 % sur les services métier ET sur l'authentification, chacun sa
# commande bloquante ; aucun seuil global sur src, qui masquerait un périmètre faible.
printf '%s\n' "$py_gate" | grep -qF 'pytest --cov=src/app --cov-report=' \
  || fail "back-python : aucune commande pytest ne produit les données de couverture"
printf '%s\n' "$py_gate" | grep -qF 'coverage report --include="src/app/*/service.py" --fail-under=80' \
  || fail "back-python : pas de commande bloquante de couverture sur les services métier"
printf '%s\n' "$py_gate" | grep -qF 'coverage report --include="src/app/auth/*" --fail-under=80' \
  || fail "back-python : pas de commande bloquante de couverture sur l'authentification"
printf '%s\n' "$py_gate" | grep -qF -- '--omit' \
  && fail "back-python : --omit dans la mesure de couverture, le périmètre serait inversé"
printf '%s\n' "$py_gate" | grep -qF -- '--cov-fail-under' \
  && fail "back-python : seuil global --cov-fail-under, qui masque un périmètre mal couvert"
printf '%s\n' "$py_min" | grep -qE '80 ?%' \
  || fail "back-python : le seuil de couverture de 80 % a disparu de « Seuil de tests minimum »"
for r in back-python python-react python-expo python-nofront minimal-python custom-python legacy-python; do refs_exist "$r"; done
grep -q '{[{%]' "$py" && fail "back-python : Jinja non rendu dans tech-python.md"
echo "  ✓ python : back seul, python×react, python×expo, front none, valeur forcée, custom, pile du cahier"
# Flutter (core/tech-flutter-preset) : une valeur de front_tech de plus. Côté front,
# les squelettes de design system suivent `front_tech != none` (registry et carte
# atomique rendus, comme pour react et expo ; décision de la fiche).
render go-flutter fullstack back_tech=go front_tech=flutter
for f in tech-go.md tech-flutter.md stack-auth.md; do has go-flutter ".ai/rules/$f"; indexed go-flutter "$f"; done
for f in tech-dotnet.md tech-python.md tech-react.md tech-expo.md stack-fullstack-dotnet-react.md; do hasnt go-flutter ".ai/rules/$f"; done
has go-flutter docs/design-system-registry.md
has go-flutter docs/atomic-design-map.md
expect_answer go-flutter back_tech go
expect_answer go-flutter front_tech flutter
expect_answer go-flutter tech_profile ""

render dotnet-flutter fullstack back_tech=dotnet front_tech=flutter
for f in tech-dotnet.md tech-flutter.md stack-auth.md; do has dotnet-flutter ".ai/rules/$f"; indexed dotnet-flutter "$f"; done
# Le contrat de paire .NET–React ne concerne pas Flutter.
for f in tech-go.md tech-python.md tech-react.md tech-expo.md stack-fullstack-dotnet-react.md; do hasnt dotnet-flutter ".ai/rules/$f"; done

render python-flutter fullstack back_tech=python front_tech=flutter
for f in tech-python.md tech-flutter.md stack-auth.md; do has python-flutter ".ai/rules/$f"; indexed python-flutter "$f"; done
for f in tech-go.md tech-dotnet.md tech-react.md tech-expo.md stack-fullstack-dotnet-react.md; do hasnt python-flutter ".ai/rules/$f"; done

render flutter-noback fullstack back_tech=none front_tech=flutter
has flutter-noback .ai/rules/tech-flutter.md
has flutter-noback .ai/rules/stack-auth.md
indexed flutter-noback tech-flutter.md
for f in tech-go.md tech-dotnet.md tech-python.md tech-react.md tech-expo.md stack-fullstack-dotnet-react.md; do hasnt flutter-noback ".ai/rules/$f"; done
expect_answer flutter-noback back_tech none
expect_answer flutter-noback front_tech flutter

# Question sautée par le profil, valeur fournie : stockée, sinon l'update la perd.
render minimal-flutter minimal front_tech=flutter
has minimal-flutter .ai/rules/tech-flutter.md
expect_answer minimal-flutter front_tech flutter
# Preset rendu sans son scope : repli des chemins sur core.md.
render custom-flutter custom front_tech=flutter
has custom-flutter .ai/rules/tech-flutter.md
hasnt custom-flutter .ai/rules/front.md
grep -qF '.ai/rules/core.md' "$tmp/custom-flutter/.ai/rules/tech-flutter.md" \
  || fail "custom-flutter : tech-flutter.md ne retombe pas sur core.md sans scope front"
grep -qF '.ai/rules/front.md' "$tmp/go-flutter/.ai/rules/tech-flutter.md" \
  || fail "go-flutter : tech-flutter.md ne renvoie pas à front.md avec le scope front"
# La valeur explicite l'emporte sur l'ancien tech_profile.
render legacy-flutter fullstack tech_profile=fullstack-dotnet-react front_tech=flutter
has legacy-flutter .ai/rules/tech-flutter.md
has legacy-flutter .ai/rules/tech-dotnet.md
hasnt legacy-flutter .ai/rules/tech-react.md
hasnt legacy-flutter .ai/rules/stack-fullstack-dotnet-react.md
# Les autres valeurs ne rendent jamais le preset Flutter.
for r in go-expo dotnet-react go-react back-go back-python python-react none; do hasnt "$r" .ai/rules/tech-flutter.md; done

# Contenu du preset (PRE-6) : la pile du cahier (§ 7), les commandes bloquantes
# exécutables par le futur socle, le format d'erreur unique de stack-auth.md.
fl="$tmp/go-flutter/.ai/rules/tech-flutter.md"
for term in Dart go_router Riverpod flutter_appauth flutter_secure_storage OpenAPI 'dart format' \
  'flutter analyze' 'flutter test' 'flutter pub get --enforce-lockfile' 'openapi-generator-cli' \
  'application/problem+json' 'pubspec.lock' 'apps/mobile'; do
  grep -qF -- "$term" "$fl" || fail "go-flutter : tech-flutter.md ne cite pas « $term »"
done
# Les commandes elles-mêmes, entières, dans la sous-section « Commandes bloquantes »
# (et nulle part ailleurs : une commande citée ailleurs ne bloque rien).
gate="$(awk '/^### Commandes bloquantes$/{on=1;next} /^### /{on=0} on' "$fl")"
for cmd in \
  'flutter pub get --enforce-lockfile' \
  'osv-scanner scan source --lockfile=pubspec.lock' \
  "dart pub outdated --json --show-all > outdated.json && ! grep -q '\"isDiscontinued\": *true' outdated.json" \
  'dart format --output=none --set-exit-if-changed .' \
  'flutter analyze' \
  'flutter test --coverage' \
  "lcov --ignore-errors unused --extract coverage/lcov.info '*lib/features/*/application/*' '*lib/features/*/data/*' '*lib/features/*/domain/*' '*lib/core/auth/*' -o coverage/perimeter.info" \
  'test -s coverage/perimeter.info' \
  "files=\"\$(find lib \\( -path 'lib/features/*/application/*' -o -path 'lib/features/*/data/*' -o -path 'lib/features/*/domain/*' -o -path 'lib/core/auth/*' \\) -name '*.dart' ! -name '*.g.dart')\" && test -n \"\$files\" && missing=\"\$(echo \"\$files\" | while read -r f; do grep -qE \"^SF:(.*/)?\$f\\\$\" coverage/lcov.info || echo \"\$f\"; done)\" && test -z \"\$missing\"" \
  'lcov --summary coverage/perimeter.info --fail-under-lines 80' \
  'openapi-generator-cli generate -i ../../apps/api/openapi.yaml -g dart-dio -o ../../packages/api-client' \
  'dart run build_runner build --delete-conflicting-outputs' \
  's="$(git status --porcelain -- ../../packages/api-client)" && test -z "$s"' \
  'flutter gen-l10n' \
  'flutter build apk --debug'; do
  grep -qF -- "\`$cmd\`" <<<"$gate" || fail "go-flutter : commande bloquante « $cmd » absente de la sous-section Commandes bloquantes"
done
# Les commandes de contrôle doivent détecter ce qu'elles annoncent, pas seulement exister.
# (1) « Client à jour » : `git diff --exit-code` laisserait passer un fichier ajouté ou
#     un changement indexé ; la commande retenue doit échouer sur modification, ajout
#     et changement indexé, et réussir sur un arbre inchangé.
gitcheck="$(grep -F 'git status --porcelain' <<<"$gate" | sed -E 's/^- Client sans différence : `(.*)` \(échoue.*$/\1/; s#\.\./\.\./packages/api-client#pkg#')"
[[ -n "$gitcheck" && "$gitcheck" == *'pkg'* ]] || fail "go-flutter : commande « Client sans différence » introuvable"
gc="$tmp/gitcheck"; mkdir -p "$gc/pkg"
( cd "$gc" && git init -q && echo a > pkg/a.dart && git add -A \
    && git -c user.email=t@t -c user.name=t commit -qm init >/dev/null )
( cd "$gc" && bash -c "$gitcheck" ) || fail "contrôle du client généré : échoue sur un arbre inchangé"
echo b >> "$gc/pkg/a.dart"
( cd "$gc" && bash -c "$gitcheck" ) && fail "contrôle du client généré : laisse passer une modification"
( cd "$gc" && git checkout -q -- pkg/a.dart && echo n > pkg/new.dart )
( cd "$gc" && bash -c "$gitcheck" ) && fail "contrôle du client généré : laisse passer un fichier ajouté"
( cd "$gc" && git add pkg/new.dart )
( cd "$gc" && bash -c "$gitcheck" ) && fail "contrôle du client généré : laisse passer un changement indexé"
# Une erreur de Git ne doit pas passer pour un succès.
mkdir -p "$tmp/failbin"
printf '#!/bin/sh\nexit 128\n' > "$tmp/failbin/git"; chmod +x "$tmp/failbin/git"
( cd "$gc" && git checkout -q -- . 2>/dev/null; git reset -q 2>/dev/null; rm -f pkg/new.dart )
( cd "$gc" && PATH="$tmp/failbin:$PATH" bash -c "$gitcheck" >/dev/null 2>&1 ) && fail "contrôle du client généré : une erreur de Git est prise pour un succès"
grep -qF 'git diff --exit-code' <<<"$gate" && fail "go-flutter : un git diff --exit-code subsiste dans les commandes bloquantes"
# (1b) Paquets abandonnés : la commande du preset est rejouée avec un faux `dart` ;
#      seul un résultat sain réussit (abandonné à jour, abandonné ancien, échec de Dart : refus).
disc="$(grep -F 'dart pub outdated --json --show-all' <<<"$gate" | sed -E 's/^- `([^`]*)`.*/\1/')"
[[ -n "$disc" ]] || fail "go-flutter : commande de contrôle des paquets abandonnés introuvable"
fakebin="$tmp/fakebin"; mkdir -p "$fakebin" "$tmp/disc"
printf '#!/bin/sh\ncat "$FAKE_DART_OUT"\nexit "${FAKE_DART_RC:-0}"\n' > "$fakebin/dart"; chmod +x "$fakebin/dart"
run_disc() { # <json> <code retour de dart> -> code retour de la commande du preset
  printf '%s\n' "$1" > "$tmp/disc/in.json"
  ( cd "$tmp/disc" && PATH="$fakebin:$PATH" FAKE_DART_OUT="$tmp/disc/in.json" FAKE_DART_RC="$2" bash -c "$disc" >/dev/null 2>&1 )
}
run_disc '{"packages":[{"package":"a","isDiscontinued": false,"current":{"version":"1.0.0"},"latest":{"version":"1.0.0"}}]}' 0 \
  || fail "paquets abandonnés : un résultat sain est refusé"
run_disc '{"packages":[{"package":"a","isDiscontinued": true,"current":{"version":"1.0.0"},"latest":{"version":"1.0.0"}}]}' 0 \
  && fail "paquets abandonnés : un paquet abandonné déjà à jour passe"
run_disc '{"packages":[{"package":"a","isDiscontinued": true,"current":{"version":"1.0.0"},"latest":{"version":"2.0.0"}}]}' 0 \
  && fail "paquets abandonnés : un paquet abandonné ancien passe"
run_disc '{"packages":[]}' 69 \
  && fail "paquets abandonnés : un échec de dart est pris pour un succès"
# (2) Couverture : les motifs du preset doivent sélectionner les quatre répertoires du
#     périmètre dans un rapport aux chemins relatifs (sortie de Flutter) comme absolus,
#     et rien d'autre ; un périmètre vide doit échouer ; 80 % est le seuil.
cov="$tmp/cov"; mkdir -p "$cov/coverage"
pats="$(grep -oE "'\*lib/[^']*'" <<<"$gate" | tr -d "'")"
[[ "$(wc -l <<<"$pats" | tr -d ' ')" -eq 4 ]] || fail "go-flutter : quatre motifs de périmètre attendus dans la commande lcov"
glob2re() { printf '^%s$' "$(printf '%s' "$1" | sed 's/[.[\^$+?(){}|]/\\&/g; s/\*/.*/g')"; }
selected() { # <rapport> -> chemins sélectionnés par les motifs du preset
  local sf p re
  while IFS= read -r sf; do
    while IFS= read -r p; do
      re="$(glob2re "$p")"
      if printf '%s' "$sf" | grep -Eq "$re"; then echo "$sf"; break; fi
    done <<<"$pats"
  done < <(grep '^SF:' "$1" | sed 's/^SF://')
}
rec() { # <fichier> <lignes couvertes sur 10> : enregistrement LCOV complet (DA, LF, LH)
  local n
  printf 'SF:%s\n' "$1"
  for n in 1 2 3 4 5 6 7 8 9 10; do
    if [[ "$n" -le "$2" ]]; then printf 'DA:%s,1\n' "$n"; else printf 'DA:%s,0\n' "$n"; fi
  done
  printf 'LF:10\nLH:%s\nend_of_record\n' "$2"
}
build_report() { # <lignes couvertes sur 10 pour le périmètre> <fichier>
  {
    for f in lib/features/notes/application/notes_provider.dart lib/features/notes/data/notes_repository.dart \
      lib/features/notes/domain/note.dart lib/core/auth/session.dart /work/app/lib/core/auth/token_store.dart; do
      rec "$f" "$1"
    done
    for f in lib/features/notes/presentation/notes_screen.dart lib/ui/common/app_button.dart; do
      rec "$f" 0
    done
  } > "$2"
}
scope_pct() { # <rapport> -> pourcentage de lignes du périmètre, -1 si périmètre vide
  local f lf lh tlf=0 tlh=0
  while IFS= read -r f; do
    lf="$(awk -v f="$f" -F: '/^SF:/{on=($2==f)} on&&/^DA:/{n++} END{print n+0}' "$1")"
    lh="$(awk -v f="$f" -F'[:,]' '/^SF:/{on=($2==f)} on&&/^DA:/&&$3>0{n++} END{print n+0}' "$1")"
    tlf=$((tlf + lf)); tlh=$((tlh + lh))
  done < <(selected "$1")
  if [[ "$tlf" -eq 0 ]]; then echo -1; else echo $((tlh * 100 / tlf)); fi
}
build_report 8 "$cov/ok.info"
[[ "$(selected "$cov/ok.info" | wc -l | tr -d ' ')" -eq 5 ]] || fail "couverture : les motifs du preset ne sélectionnent pas les cinq fichiers du périmètre"
selected "$cov/ok.info" | grep -qE 'presentation|lib/ui/' && fail "couverture : un fichier hors périmètre est sélectionné"
[[ "$(scope_pct "$cov/ok.info")" -ge 80 ]] || fail "couverture : 80 % exactement refusé"
build_report 7 "$cov/low.info"
got="$(scope_pct "$cov/low.info")"
[[ "$got" -ge 0 && "$got" -lt 80 ]] || fail "couverture : 70 % accepté ou mal mesuré ($got)"
rec lib/features/notes/presentation/notes_screen.dart 10 > "$cov/empty-scope.info"
[[ "$(scope_pct "$cov/empty-scope.info")" -eq -1 ]] || fail "couverture : un périmètre vide n'est pas détecté"
# (3) Rapport complet : un fichier du périmètre absent du rapport doit faire échouer la commande
#     du preset (rejouée dans un projet témoin).
full="$(grep -F 'Rapport complet' <<<"$gate" | sed -E 's/^- Rapport complet : `(.*)` \(échoue.*$/\1/')"
[[ -n "$full" ]] || fail "go-flutter : commande « Rapport complet » introuvable"
proj="$tmp/covproj"; mkdir -p "$proj/coverage" "$proj/lib/features/notes/application" "$proj/lib/features/notes/data" \
  "$proj/lib/features/notes/domain" "$proj/lib/core/auth" "$proj/lib/features/notes/presentation"
for f in lib/features/notes/application/provider.dart lib/features/notes/data/repo.dart lib/features/notes/domain/note.dart \
  lib/core/auth/session.dart lib/features/notes/presentation/screen.dart; do : > "$proj/$f"; done
: > "$proj/lib/features/notes/data/repo.g.dart"
rec lib/features/notes/application/provider.dart 10 > "$proj/coverage/lcov.info"
rec lib/features/notes/data/repo.dart 10 >> "$proj/coverage/lcov.info"
rec lib/features/notes/domain/note.dart 10 >> "$proj/coverage/lcov.info"
( cd "$proj" && bash -c "$full" >/dev/null 2>&1 ) && fail "rapport complet : un fichier du périmètre absent du rapport passe"
rec /work/app/lib/core/auth/session.dart 10 >> "$proj/coverage/lcov.info"
( cd "$proj" && bash -c "$full" >/dev/null 2>&1 ) || fail "rapport complet : un rapport complet (chemins relatifs et absolus, fichier généré ignoré) est refusé"
# Même résultat avec `pipefail`, et avec beaucoup de fichiers absents du rapport (la
# commande ne doit pas dépendre de l'arrêt anticipé d'un tube).
( cd "$proj" && bash -o pipefail -c "$full" >/dev/null 2>&1 ) || fail "rapport complet : refusé avec pipefail sur un rapport complet"
mkdir -p "$proj/lib/features/notes/data/many"
for i in $(seq 1 60); do : > "$proj/lib/features/notes/data/many/f$i.dart"; done
( cd "$proj" && bash -c "$full" >/dev/null 2>&1 ) && fail "rapport complet : soixante fichiers absents passent"
( cd "$proj" && bash -o pipefail -c "$full" >/dev/null 2>&1 ) && fail "rapport complet : soixante fichiers absents passent avec pipefail"
rm -rf "$proj/lib/features/notes/data/many"
# Une recherche qui échoue, un périmètre vide, un rapport absent : refus.
printf '#!/bin/sh\nexit 1\n' > "$tmp/failbin/find"; chmod +x "$tmp/failbin/find"
( cd "$proj" && PATH="$tmp/failbin:$PATH" bash -c "$full" >/dev/null 2>&1 ) && fail "rapport complet : un échec de find est pris pour un succès"
emptyproj="$tmp/covproj-empty"; mkdir -p "$emptyproj/lib" "$emptyproj/coverage"; cp "$proj/coverage/lcov.info" "$emptyproj/coverage/"
( cd "$emptyproj" && bash -c "$full" >/dev/null 2>&1 ) && fail "rapport complet : un périmètre vide passe"
mv "$proj/coverage/lcov.info" "$proj/coverage/lcov.info.bak"
( cd "$proj" && bash -c "$full" >/dev/null 2>&1 ) && fail "rapport complet : un rapport absent passe"
mv "$proj/coverage/lcov.info.bak" "$proj/coverage/lcov.info"
# Avec lcov réel (2.0 ou plus), la même extraction et le même seuil sont rejoués.
if command -v lcov >/dev/null 2>&1; then
  mapfile -t lcov_pats <<<"$pats"
  build_report 8 "$cov/coverage/lcov.info"
  lcov_gate() { ( cd "$cov" && rm -f coverage/perimeter.info \
      && lcov --ignore-errors unused --extract coverage/lcov.info "${lcov_pats[@]}" -o coverage/perimeter.info >/dev/null 2>&1 \
      && test -s coverage/perimeter.info \
      && lcov --summary coverage/perimeter.info --fail-under-lines 80 >/dev/null 2>&1 ); }
  build_report 8 "$cov/coverage/lcov.info"
  lcov_gate || fail "couverture : lcov réel refuse un rapport à 80 %"
  build_report 7 "$cov/coverage/lcov.info"
  lcov_gate && fail "couverture : lcov réel accepte un rapport à 70 %"
  cp "$cov/empty-scope.info" "$cov/coverage/lcov.info"
  lcov_gate && fail "couverture : lcov réel accepte un périmètre vide"
  echo "  ✓ couverture : commandes lcov réelles rejouées (80 %, 70 %, périmètre vide)"
else
  echo "  ⏭️  couverture : lcov absent, sélection et seuil vérifiés par simulation seulement"
fi
# D12 : aucun preset n'est décliné par langue (les règles du gabarit restent en français).
grep -l 'commit_language' "$repo_root"/template/.ai/rules/tech-*.md.jinja >/dev/null 2>&1 \
  && fail "un preset tech dépend de commit_language : tous les presets doivent être déclinés ensemble"
# Le seuil de couverture exigé sur un périmètre est mesuré sur ce périmètre.
tests_sec="$(awk '/^### Seuil de tests minimum$/{on=1;next} /^### /{on=0} on' "$fl")"
grep -qF 'core/auth/' <<<"$tests_sec" || fail "go-flutter : seuil de couverture sans périmètre d'authentification"
for term in '`message`' '`details`'; do
  grep -qF -- "$term" "$fl" && fail "go-flutter : tech-flutter.md définit un champ d'erreur concurrent $term"
done
for r in go-flutter dotnet-flutter python-flutter flutter-noback minimal-flutter custom-flutter legacy-flutter; do refs_exist "$r"; done
grep -q '{[{%]' "$fl" && fail "go-flutter : Jinja non rendu dans tech-flutter.md"
echo "  ✓ flutter : go, dotnet, python, sans back, valeur forcée, custom, pile du cahier"

# PRE-7 : la règle Cursor front.mdc prend en compte Flutter ; React et Expo gardent
# exactement leurs globs et leurs étapes 2 et 3.
render_cursor() {
  local name="$1" front="$2"
  printf 'agents:\n  - claude\n  - cursor\n' > "$tmp/$name.data.yml"
  copier copy --defaults --trust --data-file "$tmp/$name.data.yml" \
    --data project_name="tech-$name" --data scope_profile=fullstack \
    --data back_tech=go --data front_tech="$front" "$src" "$tmp/$name" >"$tmp/$name.log" 2>&1 \
    || { sed -n '1,30p' "$tmp/$name.log"; fail "$name : rendu copier échoué"; }
  [[ -f "$tmp/$name/.cursor/rules/front.mdc" ]] || fail "$name : .cursor/rules/front.mdc absent"
}
render_cursor cursor-flutter flutter
render_cursor cursor-react react
render_cursor cursor-expo expo
mdc_f="$tmp/cursor-flutter/.cursor/rules/front.mdc"
mdc_r="$tmp/cursor-react/.cursor/rules/front.mdc"
mdc_e="$tmp/cursor-expo/.cursor/rules/front.mdc"
grep -qxF '  - "apps/mobile/**"' "$mdc_f" || fail "cursor-flutter : glob apps/mobile absent de front.mdc"
grep -qxF '  - "**/*.dart"' "$mdc_f" || fail "cursor-flutter : glob *.dart absent de front.mdc"
grep -qF '.ai/rules/tech-flutter.md' "$mdc_f" || fail "cursor-flutter : front.mdc ne charge pas tech-flutter.md"
grep -qF 'docs/design-system-registry.md' "$mdc_f" || fail "cursor-flutter : front.mdc sans étape design system"
grep -q '{[{%]' "$mdc_f" && fail "cursor-flutter : Jinja non rendu dans front.mdc"
for m in "$mdc_r" "$mdc_e"; do
  grep -qF 'apps/mobile' "$m" && fail "$(basename "$(dirname "$(dirname "$(dirname "$m")")")") : front.mdc cite apps/mobile"
  grep -qF '.dart' "$m" && fail "$(basename "$(dirname "$(dirname "$(dirname "$m")")")") : front.mdc cite .dart"
  grep -qF 'tech-flutter' "$m" && fail "$(basename "$(dirname "$(dirname "$(dirname "$m")")")") : front.mdc cite tech-flutter"
done
grep -qxF '2. **Charger les rules tech** : `.ai/rules/tech-react.md`.' "$mdc_r" \
  || fail "cursor-react : étape 2 de front.mdc modifiée"
grep -qxF '2. **Charger les rules tech** : `.ai/rules/tech-expo.md` ; `.ai/rules/stack-auth.md` dès que le changement touche connexion, session ou appel API authentifié.' "$mdc_e" \
  || fail "cursor-expo : étape 2 de front.mdc modifiée"
# Rendu complet de React et d'Expo identique à la référence d'avant ce lot (empreinte
# du rendu sans retours chariot, calculée sur le gabarit du commit précédant le lot).
for pair in "react:ffa43ea0467d0990379265547e4016a5f4bd11999636f64381eee3f84cf2ee3d" \
  "expo:86f63e367e1004106caa85285e395b03993ca66a8ad88443845ef54b69c76b6a"; do
  t="${pair%%:*}"; want="${pair#*:}"
  printf 'agents:\n  - claude\n  - cursor\n' > "$tmp/cursor-ref-$t.yml"
  copier copy --defaults --trust --data-file "$tmp/cursor-ref-$t.yml" \
    --data project_name="tech-cursor-$t" --data scope_profile=fullstack \
    --data back_tech=go --data front_tech="$t" "$src" "$tmp/cursor-ref-$t" >"$tmp/cursor-ref-$t.log" 2>&1 \
    || fail "cursor-ref-$t : rendu copier échoué"
  got="$(tr -d '\r' < "$tmp/cursor-ref-$t/.cursor/rules/front.mdc" | sha256sum | cut -d' ' -f1)"
  [[ "$got" == "$want" ]] || fail "front.mdc $t : rendu différent de la référence d'avant le lot ($got)"
done
for m in "$mdc_r" "$mdc_e"; do
  grep -qxF '3. **Vérifier le design system** : `docs/design-system-registry.md` et `docs/atomic-design-map.md` pour respecter la nomenclature et les briques existantes (atoms/molecules/organisms).' "$m" \
    || fail "front.mdc react/expo : étape 3 modifiée"
  [[ "$(grep -c '^  - "' "$m")" -eq 11 ]] || fail "front.mdc react/expo : liste de globs modifiée"
done
echo "  ✓ front.mdc : Flutter pris en compte, React et Expo inchangés"
for r in go-expo dotnet-react go-react back-go minimal-expo custom-go; do refs_exist "$r"; done
echo "  ✓ une techno par scope : go×expo, dotnet×react, go×react, back seul, aucune, valeur forcée stockée, custom"

# ─── 3a. Compatibilité tech_profile à la création ───
render legacy-fullstack fullstack tech_profile=fullstack-dotnet-react
for f in tech-dotnet.md tech-react.md stack-fullstack-dotnet-react.md; do has legacy-fullstack ".ai/rules/$f"; done
expect_answer legacy-fullstack tech_profile fullstack-dotnet-react
expect_answer legacy-fullstack back_tech dotnet
expect_answer legacy-fullstack front_tech react

render legacy-react minimal tech_profile=react-next
has legacy-react .ai/rules/tech-react.md
hasnt legacy-react .ai/rules/tech-dotnet.md
hasnt legacy-react .ai/rules/tech-flutter.md
expect_answer legacy-react front_tech react

render legacy-dotnet backend tech_profile=dotnet-clean-cqrs
has legacy-dotnet .ai/rules/tech-dotnet.md
hasnt legacy-dotnet .ai/rules/tech-react.md
hasnt legacy-dotnet .ai/rules/tech-flutter.md
expect_answer legacy-dotnet back_tech dotnet

# Une réponse explicite l'emporte sur la valeur héritée.
render legacy-override fullstack tech_profile=fullstack-dotnet-react back_tech=go
has legacy-override .ai/rules/tech-go.md
hasnt legacy-override .ai/rules/tech-dotnet.md
hasnt legacy-override .ai/rules/tech-flutter.md
has legacy-override .ai/rules/tech-react.md
for r in legacy-fullstack legacy-react legacy-dotnet legacy-override; do refs_exist "$r"; done
echo "  ✓ tech_profile hérité : mêmes règles qu'avant, réponse explicite prioritaire"
# Matrice exhaustive : pour chaque rendu, exactement les règles attendues, ni plus
# (Python absent des rendus d'une autre techno), ni moins.
rules_are go-expo tech-go.md tech-expo.md stack-auth.md
rules_are dotnet-react tech-dotnet.md tech-react.md stack-fullstack-dotnet-react.md stack-auth.md
rules_are go-react tech-go.md tech-react.md stack-auth.md
rules_are back-go tech-go.md stack-auth.md
rules_are none
rules_are minimal-expo tech-expo.md stack-auth.md
rules_are custom-go tech-go.md stack-auth.md
rules_are back-python tech-python.md stack-auth.md
rules_are python-react tech-python.md tech-react.md stack-auth.md
rules_are python-expo tech-python.md tech-expo.md stack-auth.md
rules_are python-nofront tech-python.md stack-auth.md
rules_are minimal-python tech-python.md stack-auth.md
rules_are custom-python tech-python.md stack-auth.md
rules_are legacy-python tech-python.md tech-react.md stack-auth.md
rules_are legacy-fullstack tech-dotnet.md tech-react.md stack-fullstack-dotnet-react.md stack-auth.md
rules_are legacy-react tech-react.md stack-auth.md
rules_are legacy-dotnet tech-dotnet.md stack-auth.md
rules_are legacy-override tech-go.md tech-react.md stack-auth.md
rules_are go-flutter tech-go.md tech-flutter.md stack-auth.md
rules_are dotnet-flutter tech-dotnet.md tech-flutter.md stack-auth.md
rules_are python-flutter tech-python.md tech-flutter.md stack-auth.md
rules_are flutter-noback tech-flutter.md stack-auth.md
rules_are minimal-flutter tech-flutter.md stack-auth.md
rules_are custom-flutter tech-flutter.md stack-auth.md
rules_are legacy-flutter tech-dotnet.md tech-flutter.md stack-auth.md
echo "  ✓ matrice exhaustive : règles tech rendues = règles attendues pour 25 rendus"

# ─── 3b. Compatibilité tech_profile après copier update depuis v1.20.0 ───
if ! git -C "$repo_root" show-ref --tags --verify --quiet refs/tags/v1.20.0; then
  echo "⏭️  test-tech-stack-presets : volet update ignoré (tag v1.20.0 absent — fetch-depth: 0 requis en CI)"
  echo "✅ test-tech-stack-presets"
  exit 0
fi

# Source jetable : la candidate (arbre de travail compris) devient v999.0.0, puis
# v999.0.1 pour un second update. Un update vers un HEAD modifié enregistre une
# révision provisoire introuvable ensuite : deux tags réels évitent cet artefact
# et prouvent que les réponses tiennent d'un update à l'autre.
tpl="$tmp/tpl"
git clone -q "$repo_root" "$tpl" 2>"$tmp/clone.log" \
  || { cat "$tmp/clone.log"; fail "clone de la source échoué"; }
( cd "$repo_root" && git ls-files -co --exclude-standard -z ) \
  | ( cd "$repo_root" && xargs -0 -I{} sh -c '[ -f "$1" ] && mkdir -p "$2/$(dirname "$1")" && cp -p "$1" "$2/$1"' _ {} "$tpl" )
( cd "$repo_root" && git ls-files -d -z ) | ( cd "$tpl" && xargs -0 -r rm -f )
gitc() { git -C "$tpl" -c user.email=t@t -c user.name=t "$@"; }
gitc add -A
gitc commit -qm "candidate" --allow-empty >/dev/null
gitc tag v999.0.0
printf '\n' >> "$tpl/template/GLOSSARY.md.jinja"
gitc commit -qam "candidate + 1" >/dev/null
gitc tag v999.0.1

scenarios="
upd-fullstack|fullstack|fullstack-dotnet-react|dotnet|react
upd-react-minimal|minimal|react-next||react
upd-dotnet-backend|backend|dotnet-clean-cqrs|dotnet|
upd-generic|fullstack|generic|none|none
"
while IFS='|' read -r name scope tech want_back want_front; do
  [[ -n "$name" ]] || continue
  ws="$tmp/$name"
  copier copy --defaults --trust --vcs-ref=v1.20.0 \
    --data project_name="$name" --data scope_profile="$scope" --data tech_profile="$tech" \
    "$tpl" "$ws" >"$tmp/$name.copy.log" 2>&1 \
    || { sed -n '1,30p' "$tmp/$name.copy.log"; fail "$name : scaffold v1.20.0 échoué"; }
  before="$(cd "$ws" && find .ai/rules -name 'tech-*.md' -o -name 'stack-fullstack-*.md' | sort | tr '\n' ' ')"
  ( cd "$ws" && git init -q && git add -A \
      && git -c user.email=t@t -c user.name=t commit -qm "scaffold v1.20.0" >/dev/null )

  for ref in v999.0.0 v999.0.1; do
    ( cd "$ws" && copier update --defaults --trust --vcs-ref="$ref" --conflict=rej ) \
      >"$tmp/$name.$ref.log" 2>&1 || {
        # Copier 9.x + py3.14 peut crasher dans son _cleanup APRÈS un update réussi.
        if grep -q "Updating to template version" "$tmp/$name.$ref.log" \
           && grep -qE "_cleanup|Directory not empty|copier\._vcs\.clone" "$tmp/$name.$ref.log"; then
          :
        else
          sed -n '1,40p' "$tmp/$name.$ref.log"
          fail "$name : copier update v1.20.0 -> $ref échoué"
        fi
      }
    grep -qE "^_commit: $ref\$" "$ws/.copier-answers.yml" \
      || fail "$name : _commit n'a pas atteint $ref"
    rej="$(find "$ws" -name '*.rej' -not -path '*/.git/*' | wc -l | tr -d ' ')"
    [[ "$rej" -eq 0 ]] || fail "$name : $rej fichier(s) .rej après update vers $ref"
    for f in $before; do
      [[ -f "$ws/$f" ]] || fail "$name : $f perdu par l'update vers $ref"
    done
    [[ ! -e "$ws/.ai/rules/tech-flutter.md" ]] || fail "$name : tech-flutter.md apparu sans choix de flutter ($ref)"
    if [[ "$tech" == "generic" ]]; then
      [[ -z "$(cd "$ws" && find .ai/rules -name 'tech-*.md' -o -name 'stack-*.md')" ]] \
        || fail "$name : règle tech apparue sur un projet generic ($ref)"
      [[ -z "$(grep -E '^tech_profile:' "$ws/.copier-answers.yml" || true)" ]] \
        || fail "$name : tech_profile generic resté dans les réponses ($ref)"
    else
      [[ -f "$ws/.ai/rules/stack-auth.md" ]] || fail "$name : stack-auth.md non livré ($ref)"
      got="$(grep -E '^tech_profile:' "$ws/.copier-answers.yml" | sed 's/^[^:]*: *//' || true)"
      [[ "$got" == "$tech" ]] || fail "$name : tech_profile '$got' au lieu de '$tech' ($ref)"
    fi
    for pair in "back_tech:$want_back" "front_tech:$want_front"; do
      key="${pair%%:*}"; want="${pair#*:}"
      got="$(grep -E "^$key:" "$ws/.copier-answers.yml" | sed 's/^[^:]*: *//' || true)"
      # Vide attendu = question non posée pour ce profil : la valeur dérivée
      # sert au rendu sans être stockée ; les fichiers ci-dessus font foi.
      [[ -z "$want" || "$got" == "$want" ]] \
        || fail "$name : $key '$got' au lieu de '$want' ($ref)"
    done
    ( cd "$ws" && git add -A && git -c user.email=t@t -c user.name=t commit -qm "update $ref" >/dev/null 2>&1 || true )
  done
  echo "  ✓ $name : règles et réponses conservées après deux updates"
done < <(printf '%s\n' "$scenarios")

# ─── 3c. Python après copier update (core/tech-python-preset, PRE-4) ───
# Avec la nouvelle valeur : un projet v1.20.0 qui choisit python à l'update reçoit
# le preset sans .rej. Sans : un projet déjà en python garde preset et réponse
# d'une version candidate à la suivante.
upd_python_new="$tmp/upd-python-new"
copier copy --defaults --trust --vcs-ref=v1.20.0 \
  --data project_name=upd-python-new --data scope_profile=backend --data tech_profile=generic \
  "$tpl" "$upd_python_new" >"$tmp/upd-python-new.copy.log" 2>&1 \
  || { sed -n '1,30p' "$tmp/upd-python-new.copy.log"; fail "upd-python-new : scaffold v1.20.0 échoué"; }
( cd "$upd_python_new" && git init -q && git add -A \
    && git -c user.email=t@t -c user.name=t commit -qm "scaffold v1.20.0" >/dev/null )
( cd "$upd_python_new" && copier update --defaults --trust --vcs-ref=v999.0.0 --conflict=rej \
    --data back_tech=python ) >"$tmp/upd-python-new.log" 2>&1 || {
  if grep -q "Updating to template version" "$tmp/upd-python-new.log" \
     && grep -qE "_cleanup|Directory not empty|copier\._vcs\.clone" "$tmp/upd-python-new.log"; then :; else
    sed -n '1,40p' "$tmp/upd-python-new.log"; fail "upd-python-new : copier update v1.20.0 -> v999.0.0 échoué"
  fi
}
grep -qE "^_commit: v999.0.0$" "$upd_python_new/.copier-answers.yml" \
  || fail "upd-python-new : _commit n'a pas atteint v999.0.0"
[[ -z "$(find "$upd_python_new" -name '*.rej' -not -path '*/.git/*')" ]] || fail "upd-python-new : .rej après update"
[[ -f "$upd_python_new/.ai/rules/tech-python.md" ]] || fail "upd-python-new : tech-python.md non livré à l'update"
[[ -f "$upd_python_new/.ai/rules/stack-auth.md" ]] || fail "upd-python-new : stack-auth.md non livré à l'update"
[[ ! -e "$upd_python_new/.ai/rules/tech-go.md" ]] || fail "upd-python-new : tech-go.md livré à tort"
got="$(grep -E '^back_tech:' "$upd_python_new/.copier-answers.yml" | sed 's/^[^:]*: *//' || true)"
[[ "$got" == "python" ]] || fail "upd-python-new : back_tech '$got' au lieu de 'python'"
echo "  ✓ upd-python-new : valeur python choisie à l'update, preset livré sans .rej"

# Seconde mise à jour du MÊME projet déjà migré vers python, sans redonner back_tech :
# la réponse stockée, le preset, `_commit` et l'absence de .rej tiennent au passage suivant.
printf '
' >> "$tpl/template/GLOSSARY.md.jinja"
gitc commit -qam "candidate + 2" >/dev/null
gitc tag v999.0.2
( cd "$upd_python_new" && git add -A && git -c user.email=t@t -c user.name=t commit -qm "update v999.0.0" >/dev/null 2>&1 || true )
( cd "$upd_python_new" && copier update --defaults --trust --vcs-ref=v999.0.2 --conflict=rej )   >"$tmp/upd-python-new.2.log" 2>&1 || {
  if grep -q "Updating to template version" "$tmp/upd-python-new.2.log"      && grep -qE "_cleanup|Directory not empty|copier\._vcs\.clone" "$tmp/upd-python-new.2.log"; then :; else
    sed -n '1,40p' "$tmp/upd-python-new.2.log"; fail "upd-python-new : seconde update v999.0.0 -> v999.0.2 échouée"
  fi
}
grep -qE "^_commit: v999.0.2$" "$upd_python_new/.copier-answers.yml"   || fail "upd-python-new : _commit n'a pas atteint v999.0.2 à la seconde update"
[[ -z "$(find "$upd_python_new" -name '*.rej' -not -path '*/.git/*')" ]] || fail "upd-python-new : .rej après la seconde update"
[[ -f "$upd_python_new/.ai/rules/tech-python.md" ]] || fail "upd-python-new : tech-python.md perdu à la seconde update"
[[ -f "$upd_python_new/.ai/rules/stack-auth.md" ]] || fail "upd-python-new : stack-auth.md perdu à la seconde update"
[[ -z "$(cd "$upd_python_new" && find .ai/rules \( -name 'tech-*.md' -o -name 'stack-fullstack-*.md' \) -not -name tech-python.md)" ]]   || fail "upd-python-new : autre règle tech apparue à la seconde update"
got="$(grep -E '^back_tech:' "$upd_python_new/.copier-answers.yml" | sed 's/^[^:]*: *//' || true)"
[[ "$got" == "python" ]] || fail "upd-python-new : back_tech '$got' au lieu de 'python' à la seconde update"
echo "  ✓ upd-python-new : seconde update sans redonner back_tech, réponse, règles et _commit conservés"

upd_python_keep="$tmp/upd-python-keep"
copier copy --defaults --trust --vcs-ref=v999.0.0 \
  --data project_name=upd-python-keep --data scope_profile=backend --data back_tech=python \
  "$tpl" "$upd_python_keep" >"$tmp/upd-python-keep.copy.log" 2>&1 \
  || { sed -n '1,30p' "$tmp/upd-python-keep.copy.log"; fail "upd-python-keep : scaffold v999.0.0 échoué"; }
( cd "$upd_python_keep" && git init -q && git add -A \
    && git -c user.email=t@t -c user.name=t commit -qm "scaffold v999.0.0" >/dev/null )
( cd "$upd_python_keep" && copier update --defaults --trust --vcs-ref=v999.0.1 --conflict=rej ) \
  >"$tmp/upd-python-keep.log" 2>&1 || {
  if grep -q "Updating to template version" "$tmp/upd-python-keep.log" \
     && grep -qE "_cleanup|Directory not empty|copier\._vcs\.clone" "$tmp/upd-python-keep.log"; then :; else
    sed -n '1,40p' "$tmp/upd-python-keep.log"; fail "upd-python-keep : copier update v999.0.0 -> v999.0.1 échoué"
  fi
}
grep -qE "^_commit: v999.0.1$" "$upd_python_keep/.copier-answers.yml" \
  || fail "upd-python-keep : _commit n'a pas atteint v999.0.1"
[[ -z "$(find "$upd_python_keep" -name '*.rej' -not -path '*/.git/*')" ]] || fail "upd-python-keep : .rej après update"
[[ -f "$upd_python_keep/.ai/rules/tech-python.md" ]] || fail "upd-python-keep : tech-python.md perdu par l'update"
got="$(grep -E '^back_tech:' "$upd_python_keep/.copier-answers.yml" | sed 's/^[^:]*: *//' || true)"
[[ "$got" == "python" ]] || fail "upd-python-keep : back_tech '$got' au lieu de 'python'"
echo "  ✓ upd-python-keep : preset et réponse python conservés d'une version à la suivante"

# ─── 3d. Flutter après copier update (core/tech-flutter-preset, PRE-4) ───
# Avec la nouvelle valeur : un projet v1.20.0 qui choisit flutter à l'update reçoit
# le preset sans .rej. Sans : un projet déjà en flutter garde preset et réponse
# d'une version candidate à la suivante.
upd_flutter_new="$tmp/upd-flutter-new"
copier copy --defaults --trust --vcs-ref=v1.20.0 \
  --data project_name=upd-flutter-new --data scope_profile=fullstack --data tech_profile=generic \
  "$tpl" "$upd_flutter_new" >"$tmp/upd-flutter-new.copy.log" 2>&1 \
  || { sed -n '1,30p' "$tmp/upd-flutter-new.copy.log"; fail "upd-flutter-new : scaffold v1.20.0 échoué"; }
( cd "$upd_flutter_new" && git init -q && git add -A \
    && git -c user.email=t@t -c user.name=t commit -qm "scaffold v1.20.0" >/dev/null )
( cd "$upd_flutter_new" && copier update --defaults --trust --vcs-ref=v999.0.0 --conflict=rej \
    --data front_tech=flutter ) >"$tmp/upd-flutter-new.log" 2>&1 || {
  if grep -q "Updating to template version" "$tmp/upd-flutter-new.log" \
     && grep -qE "_cleanup|Directory not empty|copier\._vcs\.clone" "$tmp/upd-flutter-new.log"; then :; else
    sed -n '1,40p' "$tmp/upd-flutter-new.log"; fail "upd-flutter-new : copier update v1.20.0 -> v999.0.0 échoué"
  fi
}
grep -qE "^_commit: v999.0.0$" "$upd_flutter_new/.copier-answers.yml" \
  || fail "upd-flutter-new : _commit n'a pas atteint v999.0.0"
[[ -z "$(find "$upd_flutter_new" -name '*.rej' -not -path '*/.git/*')" ]] || fail "upd-flutter-new : .rej après update"
[[ -f "$upd_flutter_new/.ai/rules/tech-flutter.md" ]] || fail "upd-flutter-new : tech-flutter.md non livré à l'update"
[[ -f "$upd_flutter_new/.ai/rules/stack-auth.md" ]] || fail "upd-flutter-new : stack-auth.md non livré à l'update"
[[ ! -e "$upd_flutter_new/.ai/rules/tech-expo.md" ]] || fail "upd-flutter-new : tech-expo.md livré à tort"
got="$(grep -E '^front_tech:' "$upd_flutter_new/.copier-answers.yml" | sed 's/^[^:]*: *//' || true)"
[[ "$got" == "flutter" ]] || fail "upd-flutter-new : front_tech '$got' au lieu de 'flutter'"
echo "  ✓ upd-flutter-new : valeur flutter choisie à l'update, preset livré sans .rej"

# Seconde mise à jour sur le MÊME projet déjà migré, sans redonner la valeur :
# réponse, règles et absence de .rej doivent tenir, et un ajout du projet dans la
# règle (témoin) doit survivre à la mise à jour.
printf '\n- Règle locale du projet (témoin de conservation).\n' >> "$upd_flutter_new/.ai/rules/tech-flutter.md"
( cd "$upd_flutter_new" && git add -A \
    && git -c user.email=t@t -c user.name=t commit -qm "update v999.0.0" >/dev/null 2>&1 || true )
( cd "$upd_flutter_new" && copier update --defaults --trust --vcs-ref=v999.0.1 --conflict=rej ) \
  >"$tmp/upd-flutter-new.2.log" 2>&1 || {
  if grep -q "Updating to template version" "$tmp/upd-flutter-new.2.log" \
     && grep -qE "_cleanup|Directory not empty|copier\._vcs\.clone" "$tmp/upd-flutter-new.2.log"; then :; else
    sed -n '1,40p' "$tmp/upd-flutter-new.2.log"; fail "upd-flutter-new : second update v999.0.0 -> v999.0.1 échoué"
  fi
}
grep -qE "^_commit: v999.0.1$" "$upd_flutter_new/.copier-answers.yml" \
  || fail "upd-flutter-new : _commit n'a pas atteint v999.0.1 au second update"
[[ -z "$(find "$upd_flutter_new" -name '*.rej' -not -path '*/.git/*')" ]] || fail "upd-flutter-new : .rej après le second update"
[[ -f "$upd_flutter_new/.ai/rules/tech-flutter.md" ]] || fail "upd-flutter-new : tech-flutter.md perdu au second update"
[[ -f "$upd_flutter_new/.ai/rules/stack-auth.md" ]] || fail "upd-flutter-new : stack-auth.md perdu au second update"
[[ ! -e "$upd_flutter_new/.ai/rules/tech-expo.md" ]] || fail "upd-flutter-new : tech-expo.md livré à tort au second update"
got="$(grep -E '^front_tech:' "$upd_flutter_new/.copier-answers.yml" | sed 's/^[^:]*: *//' || true)"
[[ "$got" == "flutter" ]] || fail "upd-flutter-new : front_tech '$got' au lieu de 'flutter' après le second update"
grep -qxF -- '- Règle locale du projet (témoin de conservation).' "$upd_flutter_new/.ai/rules/tech-flutter.md" \
  || fail "upd-flutter-new : l'ajout du projet dans tech-flutter.md n'a pas survécu au second update"
echo "  ✓ upd-flutter-new : réponse et preset conservés au second update, sans redonner la valeur"

upd_flutter_keep="$tmp/upd-flutter-keep"
copier copy --defaults --trust --vcs-ref=v999.0.0 \
  --data project_name=upd-flutter-keep --data scope_profile=fullstack --data front_tech=flutter \
  "$tpl" "$upd_flutter_keep" >"$tmp/upd-flutter-keep.copy.log" 2>&1 \
  || { sed -n '1,30p' "$tmp/upd-flutter-keep.copy.log"; fail "upd-flutter-keep : scaffold v999.0.0 échoué"; }
printf '\n- Règle locale du projet (témoin de conservation).\n' >> "$upd_flutter_keep/.ai/rules/tech-flutter.md"
( cd "$upd_flutter_keep" && git init -q && git add -A \
    && git -c user.email=t@t -c user.name=t commit -qm "scaffold v999.0.0" >/dev/null )
( cd "$upd_flutter_keep" && copier update --defaults --trust --vcs-ref=v999.0.1 --conflict=rej ) \
  >"$tmp/upd-flutter-keep.log" 2>&1 || {
  if grep -q "Updating to template version" "$tmp/upd-flutter-keep.log" \
     && grep -qE "_cleanup|Directory not empty|copier\._vcs\.clone" "$tmp/upd-flutter-keep.log"; then :; else
    sed -n '1,40p' "$tmp/upd-flutter-keep.log"; fail "upd-flutter-keep : copier update v999.0.0 -> v999.0.1 échoué"
  fi
}
grep -qE "^_commit: v999.0.1$" "$upd_flutter_keep/.copier-answers.yml" \
  || fail "upd-flutter-keep : _commit n'a pas atteint v999.0.1"
[[ -z "$(find "$upd_flutter_keep" -name '*.rej' -not -path '*/.git/*')" ]] || fail "upd-flutter-keep : .rej après update"
[[ -f "$upd_flutter_keep/.ai/rules/tech-flutter.md" ]] || fail "upd-flutter-keep : tech-flutter.md perdu par l'update"
got="$(grep -E '^front_tech:' "$upd_flutter_keep/.copier-answers.yml" | sed 's/^[^:]*: *//' || true)"
[[ "$got" == "flutter" ]] || fail "upd-flutter-keep : front_tech '$got' au lieu de 'flutter'"
grep -qxF -- '- Règle locale du projet (témoin de conservation).' "$upd_flutter_keep/.ai/rules/tech-flutter.md" \
  || fail "upd-flutter-keep : l'ajout du projet dans tech-flutter.md n'a pas survécu à l'update"
echo "  ✓ upd-flutter-keep : preset et réponse flutter conservés d'une version à la suivante"

# Profil « minimal » : la question front_tech y est normalement masquée ; une réponse
# flutter donnée à l'update doit la réactiver aux updates suivants, sans la redonner.
upd_flutter_min="$tmp/upd-flutter-min"
copier copy --defaults --trust --vcs-ref=v1.20.0 \
  --data project_name=upd-flutter-min --data scope_profile=minimal --data tech_profile=generic \
  "$tpl" "$upd_flutter_min" >"$tmp/upd-flutter-min.copy.log" 2>&1 \
  || { sed -n '1,30p' "$tmp/upd-flutter-min.copy.log"; fail "upd-flutter-min : scaffold v1.20.0 échoué"; }
( cd "$upd_flutter_min" && git init -q && git add -A \
    && git -c user.email=t@t -c user.name=t commit -qm "scaffold v1.20.0" >/dev/null )
for step in "v999.0.0|--data front_tech=flutter" "v999.0.1|"; do
  ref="${step%%|*}"; extra="${step#*|}"
  # shellcheck disable=SC2086
  ( cd "$upd_flutter_min" && copier update --defaults --trust --vcs-ref="$ref" --conflict=rej $extra ) \
    >"$tmp/upd-flutter-min.$ref.log" 2>&1 || {
    if grep -q "Updating to template version" "$tmp/upd-flutter-min.$ref.log" \
       && grep -qE "_cleanup|Directory not empty|copier\._vcs\.clone" "$tmp/upd-flutter-min.$ref.log"; then :; else
      sed -n '1,40p' "$tmp/upd-flutter-min.$ref.log"; fail "upd-flutter-min : copier update vers $ref échoué"
    fi
  }
  grep -qE "^_commit: $ref\$" "$upd_flutter_min/.copier-answers.yml" || fail "upd-flutter-min : _commit n'a pas atteint $ref"
  [[ -z "$(find "$upd_flutter_min" -name '*.rej' -not -path '*/.git/*')" ]] || fail "upd-flutter-min : .rej après update vers $ref"
  [[ -f "$upd_flutter_min/.ai/rules/tech-flutter.md" ]] || fail "upd-flutter-min : tech-flutter.md absent après update vers $ref"
  [[ -f "$upd_flutter_min/.ai/rules/stack-auth.md" ]] || fail "upd-flutter-min : stack-auth.md absent après update vers $ref"
  got="$(grep -E '^front_tech:' "$upd_flutter_min/.copier-answers.yml" | sed 's/^[^:]*: *//' || true)"
  [[ "$got" == "flutter" ]] || fail "upd-flutter-min : front_tech '$got' au lieu de 'flutter' après $ref"
  if [[ "$ref" == "v999.0.0" ]]; then
    printf '\n- Règle locale du projet (témoin de conservation).\n' >> "$upd_flutter_min/.ai/rules/tech-flutter.md"
  fi
  ( cd "$upd_flutter_min" && git add -A && git -c user.email=t@t -c user.name=t commit -qm "update $ref" >/dev/null 2>&1 || true )
done
grep -qxF -- '- Règle locale du projet (témoin de conservation).' "$upd_flutter_min/.ai/rules/tech-flutter.md" \
  || fail "upd-flutter-min : l'ajout du projet n'a pas survécu au second update"
echo "  ✓ upd-flutter-min : profil minimal, flutter choisi à l'update puis conservé sans redonner la valeur"

echo "✅ test-tech-stack-presets"
