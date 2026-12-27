#!/bin/bash
# test-noyau-et-modules.sh — core/noyau-et-modules.
#
# Rendus et mises à jour réels par Copier, client `tf` simulé pour TFVC :
#   1. un nouveau projet reçoit le noyau seul ; `.ai/modules.tsv` nomme exactement les fichiers
#      que les modules ajoutent, module par module ;
#   2. le noyau seul passe ses contrôles, ses hooks ne visent aucun script absent ;
#   3. un choix de modules incohérent est refusé ;
#   4. un projet en v2.1.1 garde tout à la mise à jour, et ne garde aucun fichier de module s'il
#      choisit le noyau ; aucun `.rej` ;
#   5. TFVC : la procédure de docs/upgrading.md, jouée telle quelle, met en attente chaque fichier
#      modifié ou nouveau ; la recopie laisse les anciens fichiers, `aic.sh modules --prune --apply` les
#      supprime par `tf delete`, garde ceux en attente, et les contrôles TFVC tiennent encore ;
#   6. Git : un fichier modifié ou non suivi n'est jamais supprimé ;
#   7. sans le module « relectures », la barrière ne réclame rien, sauf en mode « refuse » ;
#   8. le noyau seul ne conseille aucun outil d'un module absent : ni le rappel de tour, ni les
#      commandes d'accueil, ni ses textes ;
#   9. retrait d'un module dont le projet a modifié un fichier : la commande affichée garde la
#      modification dans un `.rej` ; un module remis revient tel que le gabarit le livre ;
#  10. une liste `.ai/modules.tsv` qui vise un chemin hors du projet ou sous `.ai/project/` est
#      refusée avant toute suppression.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
for bin in copier jq rsync; do
  command -v "$bin" >/dev/null 2>&1 || { echo "⏭️  test-noyau-et-modules SKIP ($bin absent)"; exit 0; }
done

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-noyau.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $1" >&2; exit 1; }
ok() { echo "  ✓ $1"; }
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export AI_CONTEXT_REVIEW_REGISTRY="$tmp/registre"
unset AI_CONTEXT_VCS_PROVIDER

tous="regles contrats procedures relectures inter-depots lots"
rsync -a --exclude=.git "$repo_root/" "$tmp/src/"
render() { # <nom> [options copier]
  local name="$1"; shift
  copier copy --defaults --trust --data project_name="$name" "$@" "$tmp/src" "$tmp/$name" >"$tmp/$name.log" 2>&1
}
files_of() { (cd "$tmp/$1" && find . -type f ! -path './.git/*' ! -name .copier-answers.yml | sed 's#^\./##' | LC_ALL=C sort); }
# Fichiers du rendu <nom> que .ai/modules.tsv attribue aux modules <noms…>.
manifest_files() {
  local name="$1"; shift
  awk -F'\t' -v wanted=" $* " '
    NR == FNR { if ($1 == "chemin" && index(wanted, " " $2 " ")) paths[++n] = $3; next }
    { for (i = 1; i <= n; i++) if ($0 == paths[i] || index($0, paths[i] "/") == 1) { print; break } }
  ' "$tmp/$name/.ai/modules.tsv" <(files_of "$name")
}

# ─── 1. Noyau par défaut, liste des modules exacte ───
pids=()
render noyau & pids+=($!)
render tout --data 'modules=["regles","contrats","procedures","relectures","inter-depots","lots"]' & pids+=($!)
render regles --data 'modules=["regles"]' & pids+=($!)
render metier --data 'modules=["inter-depots"]' & pids+=($!)
render relire --data 'modules=["contrats","procedures","relectures"]' & pids+=($!)
for pid in "${pids[@]}"; do wait "$pid" || { tail -n 15 "$tmp"/*.log; fail "rendu Copier en échec"; }; done

grep -qx 'modules: \[\]' "$tmp/noyau/.copier-answers.yml" || fail "un nouveau projet ne reçoit pas le noyau seul"
check_added() { # <rendu> <modules…>
  local name="$1"; shift
  local added listed
  added="$(comm -13 <(files_of noyau) <(files_of "$name"))"
  listed="$(manifest_files "$name" "$@")"
  [[ -n "$added" && "$added" == "$listed" ]] \
    || { diff <(printf '%s\n' "$added") <(printf '%s\n' "$listed") >&2 || true; fail "$name : .ai/modules.tsv et copier.yml ne s'accordent pas"; }
}
# shellcheck disable=SC2086 # liste de noms simples
check_added tout $tous
check_added regles regles
check_added metier inter-depots
check_added relire contrats procedures relectures
[[ -z "$(comm -23 <(files_of noyau) <(files_of tout))" ]] || fail "l'installation complète perd un fichier du noyau"
# Chaque chemin de la liste existe dans l'installation complète : aucun nom périmé.
while IFS=$'\t' read -r kind _ path; do
  [[ "$kind" != chemin || -e "$tmp/tout/$path" ]] || [[ "$path" == .ai/rules/* ]] || fail "chemin inconnu dans .ai/modules.tsv : $path"
done < "$tmp/tout/.ai/modules.tsv"
ok "nouveau projet : noyau seul ; modules.tsv = fichiers réellement ajoutés"

# ─── 2. Le noyau seul se tient ───
cd "$tmp/noyau"
git init -q && git add -A && git commit -qm "chore: noyau"
bash .ai/scripts/aic.sh ship > "$tmp/ship.log" 2>&1 || { cat "$tmp/ship.log"; fail "aic.sh ship refuse le noyau seul"; }
! grep -E 'command not found|No such file|[|] ❌ [|]|quality-gate' "$tmp/ship.log" || fail "aic.sh ship : erreur dans le noyau seul"
while IFS= read -r script; do
  [[ -f "$script" ]] || fail "un hook vise $script, absent du noyau"
done < <(grep -ohE '\.ai/scripts/[a-z-]+\.sh' .claude/settings.json .codex/hooks.json .githooks/* .github/workflows/* | sort -u)
jq -e . .claude/settings.json .codex/hooks.json >/dev/null || fail "configuration d'agent illisible"
! grep -E '\.ai/(agent|quality|review|rules/(core|back|front))' .ai/index.md AGENTS.md .ai/reminder.md || fail "le noyau renvoie à un module absent"
grep -F 'demander confirmation avant de modifier' .ai/index.md >/dev/null || fail "la page ne demande plus confirmation"
[[ "$(wc -c < .ai/index.md)" -lt 3600 ]] || fail "la page de règles du noyau dépasse 3 600 octets"
printf '{"prompt":"essai"}' | bash .ai/scripts/pre-turn-reminder.sh --format=json | jq -e . >/dev/null || fail "rappel de tour en échec"
# Étape 8. Un outil d'un module absent n'est jamais conseillé : le rappel revient à chaque tour.
printf '{"prompt":"essai"}' | bash .ai/scripts/pre-turn-reminder.sh --format=json > "$tmp/rappel-noyau.json"
! grep -F 'aic-dev' "$tmp/rappel-noyau.json" || fail "noyau seul : le rappel de tour propose aic-dev, module lots absent"
( cd "$tmp/tout" && printf '{"prompt":"essai"}' | bash .ai/scripts/pre-turn-reminder.sh --format=json ) | grep -F 'aic-dev' >/dev/null \
  || fail "installation complète : le rappel de tour ne propose plus aic-dev"
# L'alerte de session longue ne cite la procédure de relais que si le module « procedures » la livre.
printf '{"type":"assistant","message":{"id":"m","usage":{"input_tokens":1,"cache_read_input_tokens":300000,"cache_creation_input_tokens":0}}}\n' > "$tmp/longue.jsonl"
alerte() { printf '{"prompt":"essai","transcript_path":"%s"}' "$tmp/longue.jsonl" | bash .ai/scripts/pre-turn-reminder.sh --format=json; }
alerte > "$tmp/alerte-noyau.json"
grep -F 'Contexte de session' "$tmp/alerte-noyau.json" >/dev/null || fail "noyau seul : l'alerte de session longue n'apparaît pas"
! grep -F 'feature-handoff.md' "$tmp/alerte-noyau.json" || fail "noyau seul : l'alerte renvoie à une procédure du module procedures, absent"
( cd "$tmp/tout" && alerte ) | grep -F 'feature-handoff.md' >/dev/null || fail "installation complète : l'alerte ne cite plus la procédure de relais"
# Le « Premier pas » du guide ne lance pas une commande absente.
! sed -n '/^## Premier pas/,/^## Agents activés/p' README_AI_CONTEXT.md | grep -E '/aic-[a-z]|aic-onboard|\.ai/rules/' \
  || fail "noyau seul : le « Premier pas » du guide conseille une commande d'un module absent"
sed -n '/^## Premier pas/,/^## Agents activés/p' "$tmp/tout/README_AI_CONTEXT.md" | grep -F '/aic-frame' >/dev/null \
  || fail "installation complète : le « Premier pas » ne cite plus /aic-frame"
# Le message affiché par Copier à l'installation est le premier texte lu : même règle.
! grep -F '.ai/rules/<scope>' "$tmp/noyau.log" || fail "noyau seul : le message d'installation renvoie aux règles par domaine, module regles absent"
grep -F '.ai/rules/<scope>' "$tmp/tout.log" >/dev/null || fail "installation complète : le message d'installation ne cite plus les règles par domaine"
# Toute consigne de changement de modules porte l'option qui garde une trace des modifications.
for texte in README_AI_CONTEXT.md .ai/OWNERSHIP.md .ai/modules.tsv; do
  ! grep -n 'copier update' "$texte" | grep -i 'module' | grep -v -- '--conflict=rej' \
    || fail "$texte : consigne de changement de modules sans --conflict=rej"
done
grep -F -- '--conflict=rej' README_AI_CONTEXT.md >/dev/null || fail "le guide ne cite plus --conflict=rej"
bash .ai/scripts/aic.sh init > "$tmp/init-noyau.log" 2>&1 || fail "aic.sh init en échec dans le noyau seul"
git config --unset core.hooksPath || true   # init active les hooks Git : la suite du test s'en passe
bash .ai/scripts/aic.sh frame "essai" > "$tmp/frame-noyau.log" 2>&1 || fail "aic.sh frame en échec dans le noyau seul"
! grep -nE '/aic-[a-z]|skill `aic-' "$tmp/init-noyau.log" "$tmp/frame-noyau.log" || fail "noyau seul : une commande d'accueil conseille un skill absent"
# « tout » n'est pas encore un dépôt Git ici : init n'y active aucun hook.
( cd "$tmp/tout" && bash .ai/scripts/aic.sh init 2>&1 ) | grep -F '/aic-frame' >/dev/null \
  || fail "installation complète : aic.sh init ne cite plus /aic-frame"
! grep -nE '\.ai/(agent|quality|review|rules/(core|back|front))' .ai/context-ignore.md README_AI_CONTEXT.md \
  || fail "noyau seul : un texte renvoie à un fichier de module absent"
for command in "knowledge search x" "dev" "onboard" "pilot" "dev-plan"; do
  rc=0
  # shellcheck disable=SC2086
  bash .ai/scripts/aic.sh $command > "$tmp/absent.log" 2>&1 || rc=$?
  [[ "$rc" -eq 2 ]] && grep "n'est pas installé" "$tmp/absent.log" >/dev/null || fail "aic.sh $command : module absent mal annoncé (code $rc)"
done
( cd "$tmp/tout" && git init -q && git add -A && git commit -qm "chore: tout" && bash .ai/scripts/aic.sh ship > "$tmp/ship-tout.log" 2>&1 ) \
  || { cat "$tmp/ship-tout.log"; fail "aic.sh ship refuse l'installation complète"; }
grep -F '| aic.sh knowledge check-links' "$tmp/ship-tout.log" >/dev/null || fail "ship ne contrôle plus les liens métier"
# Aucun texte du noyau ne cite un fichier de module absent. Chaque chemin de .ai/modules.tsv est cherché
# dans tous les fichiers livrés. Sont admis : la ligne qui nomme le module à installer, le commentaire
# d'un script, et les lignes de code ci-dessous, qui ne servent que si le module est là. Une entrée
# devenue inutile fait échouer le test, pour que la liste reste vraie.
cat > "$tmp/admis" <<'ADMIS'
.ai/modules.tsv	la liste des modules elle-même
README_AI_CONTEXT.md	le guide prévient qu'un fichier absent vient d'un module
.github/workflows/ai-context-check.yml	.github/workflows/review-evidence.yml	filtre de déclenchement
.ai/scripts/aic.sh	.ai/workflows/feature-new.md	sous module_installed procedures
.ai/scripts/aic.sh	.ai/workflows/quality-gate.md	sous module_installed procedures
.ai/scripts/aic.sh	.ai/workflows/dev.md	texte de aic.sh dev, refusé sans le module lots
.ai/scripts/audit-features.sh	.ai/workflows/feature-new.md	sous module_installed procedures
.ai/scripts/check-shims.sh	.ai/agent/response-style.md	contrôle joué si le fichier existe
.ai/scripts/check-shims.sh	.claude/output-styles/aic-restitution.md	contrôle joué si le fichier existe
.ai/scripts/pre-turn-reminder.sh	.ai/workflows/feature-handoff.md	sous module_installed procedures
.ai/scripts/review-level.sh	.ai/scripts/adverse-review.sh	classement d'un fichier modifié
.ai/scripts/review-level.sh	.ai/quality/QUALITY_GATE.md	classement d'un fichier modifié
.ai/scripts/review-level.sh	.ai/workflows/quality-gate.md	classement d'un fichier modifié
.ai/scripts/review-level.sh	.ai/workflows/dev.md	classement d'un fichier modifié
ADMIS
renvois_absents() { # <projet> : « fichier<TAB>chemin » des renvois non admis, puis des entrées inutiles
  ( cd "$1" && git ls-files -z | xargs -0 perl -e '
      my ($list, $allowed) = (shift, shift);
      my (@paths, %ok, %seen, %bad);
      open my $l, "<", $list or die; while (<$l>) { chomp; my @f = split /\t/; push @paths, $f[2] if $f[0] eq "chemin" }
      open my $a, "<", $allowed or die; while (<$a>) { chomp; my @f = split /\t/; $ok{@f > 2 ? "$f[0]\t$f[1]" : $f[0]} = 1 }
      my $re = join "|", map { quotemeta } sort { length $b <=> length $a } @paths;
      for my $file (@ARGV) {
        next if -l $file; open my $h, "<", $file or next;
        while (<$h>) {
          next if /module « [a-z-]+ »/ or ($file =~ /\.sh$|^\.githooks\// and /^\s*#/);
          while (m{(?<![\w/.-])($re)(?![\w-])}g) {
            if ($ok{$file}) { $seen{$file} = 1 } elsif ($ok{"$file\t$1"}) { $seen{"$file\t$1"} = 1 } else { $bad{"$file\t$1"} = 1 }
          }
        }
      }
      print "$_\n" for sort keys %bad; print "entrée inutile : $_\n" for grep { !$seen{$_} } sort keys %ok;
    ' "$PWD/.ai/modules.tsv" "$tmp/admis" )
}
grep -F 'absent du projet appartient à un module' README_AI_CONTEXT.md >/dev/null || fail "le guide ne prévient plus qu'un fichier cité peut venir d'un module"
renvois_absents "$tmp/noyau" > "$tmp/renvois"
[[ ! -s "$tmp/renvois" ]] || { cat "$tmp/renvois" >&2; fail "noyau seul : un texte renvoie à un fichier de module absent (« fichier, chemin »)"; }
# Témoin : un renvoi ajouté est vu.
echo 'Voir `.ai/workflows/feature-new.md`.' >> GLOSSARY.md
renvois_absents "$tmp/noyau" | grep -F $'GLOSSARY.md\t.ai/workflows/feature-new.md' >/dev/null || fail "un renvoi vers un module absent n'est pas vu"
git checkout -q -- GLOSSARY.md
grep -F '.ai/workflows/business-knowledge.md' "$tmp/tout/GLOSSARY.md" >/dev/null || fail "installation complète : le glossaire ne cite plus la procédure des règles métier"
ok "noyau seul : contrôles verts, hooks complets, commandes des modules absents annoncées, aucun outil absent conseillé"

# Chaque installation partielle passe elle aussi tous ses contrôles.
render contrats --data 'modules=["contrats"]' & pids=($!)
render procedures --data 'modules=["contrats","procedures"]' & pids+=($!)
for pid in "${pids[@]}"; do wait "$pid" || fail "rendu partiel en échec"; done
pids=()
for name in regles contrats procedures relire metier; do
  ( cd "$tmp/$name" && git init -q && git add -A && git commit -qm "chore: $name" \
      && bash .ai/scripts/aic.sh ship > "$tmp/ship-$name.log" 2>&1 ) || { cat "$tmp/ship-$name.log" >&2; exit 1; } &
  pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid" || fail "aic.sh ship refuse une installation partielle"; done
for skill in .claude/skills/aic-ship .agents/skills/aic-ship; do
  grep -F 'sans-module' "$tmp/procedures/$skill/workflow.md" >/dev/null || fail "$skill bloquerait toute livraison sans relectures"
  ! grep -F 'sans-module' "$tmp/tout/$skill/workflow.md" >/dev/null || fail "$skill : consigne inutile avec tous les modules"
done
ok "chaque installation partielle passe ses contrôles"

# ─── 3. Choix incohérents ───
for bad in '["lots"]' '["relectures","contrats"]' '["procedures"]'; do
  ! render refuse --data "modules=$bad" || fail "choix accepté à tort : $bad"
done
ok "un module sans celui qu'il demande est refusé"

# ─── 7. Barrière sans le module « relectures » ───
echo a > a.txt && git add a.txt
barrier="$(bash .ai/scripts/check-delivery-barrier.sh check --staged)" || fail "barrière en échec sans le module relectures"
grep '^BARRIERE: passe relecture=sans-module' <<< "$barrier" >/dev/null || fail "barrière : $barrier"
mkdir -p .ai/project && printf 'delivery:\n  barrier: refuse\n' > .ai/project/config.yml
barrier="$(bash .ai/scripts/check-delivery-barrier.sh check --staged || true)"
grep '^BARRIERE: refuse relecture=sans-module' <<< "$barrier" >/dev/null || fail "barrière « refuse » affaiblie : $barrier"
rm -rf .ai/project; git rm -qf --cached a.txt; rm a.txt
# Un fichier de module effacé à la main ne lève rien : seule la liste des modules compte.
( cd "$tmp/tout" && rm .ai/scripts/adverse-review.sh && echo a > a.txt && git add a.txt \
    && bash .ai/scripts/check-delivery-barrier.sh check --staged ) | grep '^BARRIERE: signale relecture=missing' >/dev/null \
  || fail "effacer adverse-review.sh suffit à lever la relecture"
ok "barrière : rien réclamé sans le module, toujours exigé en mode « refuse »"

# ─── 6. Suppression sous Git ───
mkdir -p .ai/rules .ai/agent
echo regle > .ai/rules/back.md; echo regle > .ai/rules/front.md; git add -A; git commit -qm "chore: restes"
mkdir -p .claude/skills/aic-review
echo s > .claude/skills/aic-review/SKILL.md; echo p > .claude/skills/aic-review/perso.md; git add -A; git commit -qm "chore: skill complété"
echo ajout >> .ai/rules/front.md; echo neuf > .ai/agent/posture.md
bash .ai/scripts/aic.sh modules --prune > "$tmp/prune.log" || fail "liste des restes en échec"
[[ -f .ai/rules/back.md ]] || fail "--prune sans --apply a supprimé un fichier"
rc=0; bash .ai/scripts/aic.sh modules --prune --apply > "$tmp/prune.log" || rc=$?
[[ "$rc" -eq 1 && ! -e .ai/rules/back.md && -f .ai/rules/front.md && -f .ai/agent/posture.md && -f .ai/rules/utility-reuse.md \
   && ! -e .claude/skills/aic-review/SKILL.md && -f .claude/skills/aic-review/perso.md ]] \
  || { cat "$tmp/prune.log"; fail "suppression Git : fichier modifié ou non suivi mal traité (code $rc)"; }
ok "Git : seuls les fichiers suivis et intacts sont supprimés"

# ─── 10. Liste abîmée : un chemin hors du projet ou propre au projet n'est jamais supprimé ───
cp .ai/modules.tsv "$tmp/modules.sain"
mkdir -p .ai/project && echo propre > .ai/project/index.md && git add -A && git commit -qm "chore: règles du projet"
for hostile in '../hors.txt' '/tmp/hors.txt' '.ai/project/index.md' '.ai//project/index.md' '.AI/Project/index.md' 'a/../../hors.txt' 'C:\hors.txt'; do
  cp "$tmp/modules.sain" .ai/modules.tsv
  printf 'chemin\tregles\t%s\n' "$hostile" >> .ai/modules.tsv
  rc=0; bash .ai/scripts/aic.sh modules --prune --apply > "$tmp/hostile.log" 2>&1 || rc=$?
  [[ "$rc" -eq 2 ]] && grep -F 'chemin refusé' "$tmp/hostile.log" >/dev/null && [[ -f .ai/project/index.md ]] \
    || { cat "$tmp/hostile.log"; fail "liste abîmée acceptée : $hostile (code $rc)"; }
done
cp "$tmp/modules.sain" .ai/modules.tsv
bash .ai/scripts/aic.sh modules > /dev/null || fail "liste saine refusée après l'essai des chemins hostiles"
ok "liste abîmée : chemin hors du projet ou sous .ai/project/ refusé, rien n'est supprimé"

# ─── 9. Retrait d'un module dont le projet a modifié un fichier, puis remise ───
git clone -q --no-hardlinks "$repo_root" "$tmp/tpl" 2>/dev/null
cd "$tmp/tpl"
rsync -a --delete --exclude=.git "$tmp/src/" ./
git add -A && git -c core.hooksPath=/dev/null commit -qm "candidate" --allow-empty && git tag v999.0.0

copier copy --defaults --trust --vcs-ref=v999.0.0 --data project_name=retrait \
  --data 'modules=[regles, contrats, procedures, relectures, inter-depots, lots]' "$tmp/tpl" "$tmp/retrait" >"$tmp/retrait.log" 2>&1 \
  || { tail -n 15 "$tmp/retrait.log"; fail "retrait : rendu complet en échec"; }
cd "$tmp/retrait"
git init -q && git add -A && git commit -qm "chore: tout"
echo "- regle maison du projet" >> .ai/rules/back.md && git add -A && git commit -qm "docs: regle maison"
# La commande affichée porte l'option qui garde une trace : sans elle, Copier supprime le
# fichier modifié sans `.rej` ni message (constaté avec Copier 9.19.2).
bash .ai/scripts/aic.sh modules | grep -F "copier update --conflict=rej --data 'modules=[" >/dev/null \
  || fail "aic.sh modules affiche une commande de retrait sans --conflict=rej"
copier update --defaults --trust --conflict=rej --vcs-ref=v999.0.0 \
  --data 'modules=[contrats, procedures, relectures, inter-depots, lots]' >"$tmp/retrait.upd.log" 2>&1 \
  || { tail -n 15 "$tmp/retrait.upd.log"; fail "retrait : copier update en échec"; }
[[ ! -e .ai/rules/back.md ]] || fail "retrait : le fichier du module retiré est resté"
grep -F 'regle maison du projet' .ai/rules/back.md.rej >/dev/null 2>&1 \
  || fail "retrait : la modification du projet n'est pas gardée dans un .rej"
bash .ai/scripts/aic.sh modules | grep -F 'regles : absent' >/dev/null || fail "retrait : le module regles n'est pas annoncé absent"
rm -f .ai/rules/back.md.rej && git add -A && git commit -qm "chore: sans regles"
copier update --defaults --trust --conflict=rej --vcs-ref=v999.0.0 \
  --data 'modules=[regles, contrats, procedures, relectures, inter-depots, lots]' >"$tmp/remise.upd.log" 2>&1 \
  || { tail -n 15 "$tmp/remise.upd.log"; fail "remise : copier update en échec"; }
[[ -f .ai/rules/back.md && -z "$(find . -name '*.rej')" ]] || fail "remise : le module regles ne revient pas proprement"
! grep -F 'regle maison du projet' .ai/rules/back.md >/dev/null || fail "remise : l'ajout du projet est revenu, la documentation dit l'inverse"
bash .ai/scripts/aic.sh modules | grep -F 'regles : installe' >/dev/null || fail "remise : le module regles n'est pas annoncé installé"
ok "retrait puis remise d'un module : modification du projet gardée dans un .rej, module remis tel que livré"

# ─── 4 et 5. Mise à jour depuis la v2.1.1 ───
git -C "$repo_root" rev-parse -q --verify 'refs/tags/v2.1.1^{commit}' >/dev/null \
  || { echo "⏭️  mise à jour depuis la v2.1.1 et TFVC non essayés (étiquette v2.1.1 absente : git fetch --tags)"
       echo "✅ test-noyau-et-modules PASS partiel"; exit 0; }
cd "$tmp/tpl"

start() { # <nom> <provider>
  copier copy --defaults --trust --vcs-ref=v2.1.1 --data project_name="$1" --data scope_profile=backend \
    --data vcs_provider="$2" "$tmp/tpl" "$tmp/$1" >"$tmp/$1.log" 2>&1 || { tail -n 15 "$tmp/$1.log"; fail "$1 : rendu v2.1.1"; }
}
update() { # <dossier> [options]
  local dir="$1"; shift
  ( cd "$dir" && copier update --defaults --trust --conflict=rej --vcs-ref=v999.0.0 "$@" ) >"$dir.upd.log" 2>&1 \
    || { tail -n 15 "$dir.upd.log"; fail "$(basename "$dir") : copier update en échec"; }
  [[ -z "$(find "$dir" -name '*.rej')" ]] || fail "$(basename "$dir") : .rej après la mise à jour"
}
start garde git
( cd "$tmp/garde" && git init -q && git add -A && git commit -qm v2 )
cp -R "$tmp/garde" "$tmp/allege"
update "$tmp/garde" & keep=$!
update "$tmp/allege" --data 'modules=[]' & light=$!
wait "$keep" || exit 1; wait "$light" || exit 1
[[ -z "$(git -C "$tmp/garde" ls-files --deleted)" ]] || fail "un projet existant perd des fichiers sans l'avoir demandé"
bash "$tmp/garde/.ai/scripts/aic.sh" modules | grep ' : absent' >/dev/null && fail "un projet existant perd un module"
[[ -z "$(manifest_files allege $tous)" ]] || fail "noyau choisi : des fichiers de module restent sous Git"
[[ -f "$tmp/allege/.ai/rules/utility-reuse.md" ]] || fail "noyau choisi : utility-reuse.md perdu"
# Le message affiché après la mise à jour suit la même règle que celui de l'installation.
grep -F 'Cockpit de migration' "$tmp/allege.upd.log" >/dev/null || fail "noyau choisi : message de mise à jour introuvable"
! grep -F 'aic-onboard' "$tmp/allege.upd.log" || fail "noyau choisi : le message de mise à jour conseille aic-onboard, module procedures absent"
grep -F 'aic-onboard' "$tmp/garde.upd.log" >/dev/null || fail "tout gardé : le message de mise à jour ne cite plus aic-onboard"
ok "Git, depuis la v2.1.1 : tout est gardé par défaut, tout module est retiré au choix"

start tfvc tfvc
ws="$tmp/tfvc"
mkdir -p "$ws/src" "$ws/.docs/features/back"
printf -- '---\nid: service\nscope: back\ntitle: Service\nstatus: active\ntype: feature\ndepends_on: []\ntouches:\n  - src/service.py\n---\n\n# Service\n' > "$ws/.docs/features/back/service.md"
echo code > "$ws/src/service.py"
cp -R "$ws" "$tmp/avant"
mkdir -p "$tmp/bin"
cat > "$tmp/bin/tf" <<'TF'
#!/bin/sh
case "$1" in
  status) while IFS= read -r p; do printf 'Local item: [PC] %s/%s\n' "$FAUX_TF_RACINE" "$p"; done < "$FAUX_TF_ATTENTE" ;;
  checkout) chmod u+w "$2" && printf '%s\n' "$2" >> "$FAUX_TF_ATTENTE" ;;
  add) [ -f "$2" ] && printf '%s\n' "$2" >> "$FAUX_TF_ATTENTE" ;;
  delete) printf '%s\n' "$2" >> "$FAUX_TF_JOURNAL"; rm -f "$2" ;;
  *) exit 1 ;;
esac
TF
chmod +x "$tmp/bin/tf"
export PATH="$tmp/bin:$PATH" FAUX_TF_RACINE="$ws" FAUX_TF_ATTENTE="$tmp/attente" FAUX_TF_JOURNAL="$tmp/supprimes"
: > "$FAUX_TF_ATTENTE"

# Les étapes 1 à 5 sont jouées telles qu'écrites dans docs/upgrading.md : seuls les chemins, la
# version visée et le choix des modules changent. Fichiers en lecture seule, comme sous TFVC.
find "$ws" -type f -exec chmod a-w {} +
awk '/^## Mettre à jour un workspace TFVC/ { s = 1 } s && /^# 5 bis/ { exit } b { print } s && /^```bash/ { b = 1 }' \
  "$repo_root/docs/upgrading.md" \
  | sed -e "s#/tmp/aic-#$tmp/aic-#g" -e "s#/chemin/workspace-tfvc#$ws#g" \
        -e "s#^copier update .*#& --vcs-ref=v999.0.0 --data 'modules=[]'#" > "$tmp/procedure.sh"
grep '^copier update .*v999' "$tmp/procedure.sh" >/dev/null && grep 'tf add' "$tmp/procedure.sh" >/dev/null \
  || fail "TFVC : procédure introuvable dans docs/upgrading.md"
bash -euo pipefail "$tmp/procedure.sh" > "$tmp/procedure.log" 2>&1 || { tail -n 20 "$tmp/procedure.log"; fail "TFVC : procédure en échec"; }
! grep -E 'À REPRENDRE|\.rej$' "$tmp/procedure.log" || fail "TFVC : procédure incomplète"
cp "$FAUX_TF_ATTENTE" "$tmp/extraits"
# Tout fichier changé ou nouveau est en attente ; aucun autre ne l'est.
{ diff -rq "$tmp/avant" "$ws" || true; } | sed -n -e "s#^Files .* and $ws/\(.*\) differ\$#\1#p" \
  -e "s#^Only in $ws: #./#p" -e "s#^Only in $ws/\(.*\): #\1/#p" | sed 's#^\./##' | LC_ALL=C sort > "$tmp/changes"
LC_ALL=C sort "$tmp/extraits" | cmp - "$tmp/changes" || { LC_ALL=C sort "$tmp/extraits" | diff - "$tmp/changes" || true; fail "TFVC : fichiers changés et changements en attente diffèrent"; }
grep -Fx .ai/modules.tsv "$tmp/extraits" >/dev/null || fail "TFVC : un fichier nouveau n'est pas ajouté"
[[ -f "$ws/.ai/workflows/dev.md" ]] || fail "TFVC : la recopie devait laisser les anciens fichiers"
[[ ! -e "$ws/.git" ]] || fail "TFVC : un .git est arrivé dans l'espace de travail"

cd "$ws"
echo .ai/rules/back.md > "$FAUX_TF_ATTENTE"
rc=0; bash .ai/scripts/aic.sh modules --prune --apply > "$tmp/tfvc.log" 2>&1 || rc=$?
[[ "$rc" -eq 1 && -f .ai/rules/back.md ]] && grep 'gardé (changement en attente) : .ai/rules/back.md' "$tmp/tfvc.log" >/dev/null \
  || { cat "$tmp/tfvc.log"; fail "TFVC : un changement en attente n'est pas protégé (code $rc)"; }
cp "$tmp/extraits" "$FAUX_TF_ATTENTE"
bash .ai/scripts/aic.sh modules --prune --apply > "$tmp/tfvc.log" 2>&1 || { cat "$tmp/tfvc.log"; fail "TFVC : suppression en échec"; }
[[ -z "$(manifest_files tfvc $tous)" ]] || fail "TFVC : des fichiers de module restent"
[[ "$(wc -l < "$FAUX_TF_JOURNAL")" -gt 50 ]] || fail "TFVC : suppressions faites sans tf delete"
for kept in .ai/scripts/tfvc-checkin-guard.sh .ai/scripts/_vcs.sh .ai/scripts/check-delivery-barrier.sh .ai/scripts/stop-doc-gate.sh .ai/.tfignore src/service.py; do
  [[ -f "$kept" ]] || fail "TFVC : $kept perdu"
done
grep -F 'tfvc-checkin-guard.sh' .claude/settings.json >/dev/null || fail "TFVC : avertissement avant archivage perdu"
grep -F 'check-feature-freshness.sh --staged --strict' .ai/index.md >/dev/null && ! grep -F 'git add' .ai/index.md \
  || fail "TFVC : la page ne donne pas la bonne commande de contrôle"
bash .ai/scripts/aic.sh ship > "$tmp/tfvc-ship.log" 2>&1 || { cat "$tmp/tfvc-ship.log"; fail "TFVC : ship refuse le noyau"; }
echo src/service.py > "$FAUX_TF_ATTENTE"
! bash .ai/scripts/check-feature-freshness.sh --staged --strict >/dev/null 2>&1 || fail "TFVC : fiche oubliée non signalée"
printf 'src/service.py\n.docs/features/back/service.md\n' > "$FAUX_TF_ATTENTE"
bash .ai/scripts/check-feature-freshness.sh --staged --strict >/dev/null 2>&1 || fail "TFVC : fiche à jour refusée"
ok "TFVC, depuis la v2.1.1 : restes supprimés par tf delete, contrôles conservés"

echo "✅ test-noyau-et-modules PASS"
