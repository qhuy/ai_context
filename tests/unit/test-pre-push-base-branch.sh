#!/bin/bash
# test-pre-push-base-branch.sh — workflow/git-hooks : le vrai hook pre-push refuse un envoi
# forcé ou une suppression sur la branche par défaut du dépôt distant, et rien d'autre.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-pre-push.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }

cmp -s "$repo_root/.githooks/pre-push" "$repo_root/template/.githooks/pre-push.jinja" || fail "miroir différent"
[[ -x "$repo_root/.githooks/pre-push" && -x "$repo_root/template/.githooks/pre-push.jinja" ]] || fail "hook non exécutable"

# Branche par défaut « tronc » : aucun nom usuel n'est écrit en dur.
git init -q --bare "$tmp/distant.git"
git -C "$tmp/distant.git" symbolic-ref HEAD refs/heads/tronc
git init -q "$tmp/w"
cd "$tmp/w"
git symbolic-ref HEAD refs/heads/tronc
git config user.email t@example.com
git config user.name T
mkdir .githooks
cp -p "$repo_root/.githooks/pre-push" .githooks/
# Un projet installé porte le lecteur commun : sans lui, le réglage de la barrière ne se lit pas et
# l'envoi est refusé (cas vérifié à la fin). La barrière elle-même manque : elle tombe en panne.
mkdir -p .ai/scripts
cp -p "$repo_root/.ai/scripts/_lib.sh" .ai/scripts/
git config core.hooksPath .githooks
git remote add origin "$tmp/distant.git"

commit() { git commit -q --allow-empty -m "$1"; }
rewrite() { git commit -q --allow-empty --amend -m "$1"; }
accepted() { local label="$1"; shift; out="$(git push "$@" 2>&1)" || { echo "$out"; fail "$label : refusé à tort"; }; }
refused() {
  local label="$1" before; shift
  before="$(git -C "$tmp/distant.git" for-each-ref)"
  if out="$(git push "$@" 2>&1)"; then fail "$label : accepté"; fi
  grep -qF "Envoi refusé" <<<"$out" || { echo "$out"; fail "$label : message du hook absent"; }
  [[ "$(git -C "$tmp/distant.git" for-each-ref)" == "$before" ]] || fail "$label : le dépôt distant a changé"
}

commit un
accepted "premier envoi dans un dépôt vide" origin tronc
commit deux
accepted "avance normale" origin tronc
commit trois
accepted "option de forçage sans réécriture" --force origin tronc
accepted "nouvelle branche" origin HEAD:essai
accepted "étiquette" origin HEAD:refs/tags/v1
rewrite "trois bis"
accepted "envoi forcé sur une autre branche" --force origin HEAD:essai
accepted "étiquette déplacée" --force origin HEAD:refs/tags/v1
accepted "suppression d'une autre branche" origin :essai

refused "envoi forcé sur la base" --force origin tronc
refused "envoi forcé par +" origin +tronc
refused "envoi forcé avec bail" --force-with-lease origin tronc
refused "suppression de la base" origin :tronc
refused "base au milieu d'un envoi multiple" --force origin HEAD:autre tronc
refused "dépôt distant donné par son adresse" --force "$tmp/distant.git" tronc

# Adresse d'envoi différente de l'adresse de lecture : la base protégée est celle de l'envoi.
git clone -q --bare "$tmp/distant.git" "$tmp/lecture.git"
git -C "$tmp/lecture.git" branch -q lecture tronc
git -C "$tmp/lecture.git" symbolic-ref HEAD refs/heads/lecture
git config remote.origin.url "$tmp/lecture.git"
git config remote.origin.pushurl "$tmp/distant.git"
git fetch -q origin
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/lecture
refused "adresse d'envoi distincte" --force origin tronc
accepted "base du dépôt de lecture, ordinaire à l'envoi" origin HEAD~1:refs/heads/lecture
accepted "base du dépôt de lecture, réécrite à l'envoi" --force origin HEAD:lecture
git config --unset remote.origin.pushurl
git config remote.origin.url "$tmp/distant.git"

# Branche distante réécrite par un tiers et inconnue localement : forcer l'écraserait.
git clone -q "$tmp/distant.git" "$tmp/tiers"
git -C "$tmp/tiers" -c user.email=u@example.com -c user.name=U commit -q --allow-empty -m tiers
git -C "$tmp/tiers" push -q origin tronc
refused "commit distant inconnu localement" --force origin tronc

# Branche par défaut introuvable : signalé, jamais refusé.
git -C "$tmp/distant.git" symbolic-ref HEAD refs/heads/absente
git symbolic-ref -d refs/remotes/origin/HEAD 2>/dev/null || true
accepted "branche par défaut inconnue" --force origin tronc
grep -qF "non contrôlé" <<<"$out" || { echo "$out"; fail "branche par défaut inconnue : avertissement absent"; }

# Lecteur commun absent et barrière absente : réglage illisible, envoi refusé, contournement dit.
rm .ai/scripts/_lib.sh
before="$(git -C "$tmp/distant.git" for-each-ref)"
if out="$(git push origin HEAD:refs/heads/sans-lecteur 2>&1)"; then fail "lecteur absent : accepté"; fi
grep -qF "réglage delivery.barrier illisible ; envoi refusé" <<<"$out" || { echo "$out"; fail "lecteur absent : refus non expliqué"; }
grep -qF "git push --no-verify" <<<"$out" || { echo "$out"; fail "lecteur absent : contournement non dit"; }
[[ "$(git -C "$tmp/distant.git" for-each-ref)" == "$before" ]] || fail "lecteur absent : le dépôt distant a changé"

echo "✅ test-pre-push-base-branch PASS"
