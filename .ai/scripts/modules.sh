#!/bin/bash
# modules.sh — Modules facultatifs d'ai_context (core/noyau-et-modules).
#
# Usage :
#   bash .ai/scripts/aic.sh modules                  état des modules et fichiers restés d'un module absent
#   bash .ai/scripts/aic.sh modules --prune          liste ce qui serait supprimé, sans rien changer
#   bash .ai/scripts/aic.sh modules --prune --apply  supprime ces fichiers
#
# Le choix des modules est la réponse `modules` de `.copier-answers.yml` ; `copier update`
# le reporte dans `.ai/modules.tsv`, seule source lue ici. Sous Git, `copier update` retire
# lui-même les fichiers d'un module enlevé. Dans un espace de travail TFVC, la mise à jour
# recopie les fichiers sans supprimer les anciens : `--prune` termine le travail.
#
# Une suppression doit pouvoir être annulée :
#   - Git  : fichier suivi et sans modification en cours, sinon il est gardé et signalé ;
#   - TFVC : fichier sans changement en attente, supprimé par `tf delete` (annulé par `tf undo`) ;
#   - sans gestionnaire de version : rien n'est supprimé.
# Seuls des fichiers nommés dans `.ai/modules.tsv` sont visés, par un chemin relatif au projet,
# sans `..`, hors `.ai/project/` : toute autre ligne `chemin` rend la liste illisible.
# Un fichier que le projet a modifié puis enregistré (commit, archivage) est supprimé comme
# les autres : seule une modification en cours le fait garder. Relire la liste avant --apply.
# Codes : 0 ; 1 fichier gardé ou suppression refusée ; 2 usage ou `.ai/modules.tsv` illisible.

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

prune=0 apply=0
for arg in "$@"; do
  case "$arg" in
    --prune) prune=1 ;;
    --apply) apply=1 ;;
    -h|--help) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "modules.sh : argument inconnu '$arg'" >&2; exit 2 ;;
  esac
done
[[ "$apply" -eq 0 || "$prune" -eq 1 ]] || { echo "modules.sh : --apply demande --prune" >&2; exit 2; }

cd "$script_dir/../.."
manifest=".ai/modules.tsv"
if [[ ! -r "$manifest" ]]; then
  echo "modules.sh : $manifest absent ou illisible ; lancer copier update (docs/upgrading.md)" >&2
  exit 2
fi

names=() states=() labels=() path_modules=() paths=()
while IFS=$'\t' read -r kind a b _ d || [[ -n "$kind" ]]; do
  case "$kind" in
    # Retour chariot retiré hors de la liste : sous Windows, bash l'efface du motif dans `+=( … )`.
    module) d="${d%$'\r'}"; names+=("$a"); states+=("$b"); labels+=("$d") ;;
    chemin)
      b="${b%$'\r'}"
      # La liste désigne ce qui peut être supprimé : un chemin qui sort du projet ou qui vise
      # les fichiers propres au projet n'y a pas sa place, même dans une liste abîmée.
      # Casse ignorée : sur un disque qui ne la distingue pas, « .AI/Project » est le même dossier.
      shopt -s nocasematch
      case "/$b/" in
        *//*|*/../*|*/./*|/.ai/project/*|/[A-Za-z]:*|*\\*)
          echo "modules.sh : chemin refusé dans $manifest : '$b' (attendu : chemin relatif au projet, sans « .. » ni « // », hors .ai/project/)" >&2
          exit 2 ;;
      esac
      shopt -u nocasematch
      path_modules+=("$a"); paths+=("$b") ;;
  esac
done < "$manifest"
if [[ -z "${names[*]:-}" ]]; then
  echo "modules.sh : aucun module lu dans $manifest" >&2
  exit 2
fi

echo "Noyau : fiches, recherche, injection, règles du projet et contrôles (toujours installé)"
leftovers=()
for i in "${!names[@]}"; do
  found=0
  for j in "${!paths[@]}"; do
    [[ "${path_modules[$j]}" == "${names[$i]}" && -f "${paths[$j]}" ]] || continue
    found=$((found + 1))
    [[ "${states[$i]}" != absent ]] || leftovers+=("${paths[$j]}")
  done
  note=""
  [[ "${states[$i]}" != absent || "$found" -eq 0 ]] || note=" ; $found fichier(s) resté(s)"
  [[ "${states[$i]}" == absent || "$found" -gt 0 ]] || note=" ; ⚠️ aucun fichier présent"
  echo "- ${names[$i]} : ${states[$i]}$note (${labels[$i]})"
done

if [[ -z "${leftovers[*]:-}" ]]; then
  echo "Aucun fichier resté d'un module absent."
  if [[ "$prune" -eq 0 ]]; then
    echo "Changer de modules : copier update --conflict=rej --data 'modules=[regles, …]' (docs/upgrading.md, « Choisir ses modules »)."
    echo "Garder --conflict=rej : sans cette option, ce que le projet a modifié dans un fichier retiré est supprimé sans trace."
  fi
  exit 0
fi

echo
echo "Fichiers restés de modules absents :"
printf -- '- %s\n' "${leftovers[@]}"
if [[ "$prune" -eq 0 ]]; then
  echo "Les supprimer : bash .ai/scripts/aic.sh modules --prune --apply"
  exit 0
fi
if [[ "$apply" -eq 0 ]]; then
  echo "Rien n'est supprimé. Relire la liste (une règle du projet a pu y être ajoutée), puis relancer avec --apply."
  exit 0
fi

provider="$(vcs_provider)"
pending=""
case "$provider" in
  git) ;;
  tfvc)
    pending="$(vcs_pending_paths)" || { echo "Rien n'est supprimé : tf status en échec." >&2; exit 1; }
    tf_cmd="$(_vcs_tf_cmd)" ;;
  *) echo "Rien n'est supprimé : sans gestionnaire de version, la suppression ne pourrait pas être annulée." >&2; exit 1 ;;
esac

kept=0 removed=0
for target in "${leftovers[@]}"; do
  if [[ "$provider" == git ]]; then
    if ! git ls-files --error-unmatch -- ":(literal)$target" >/dev/null 2>&1 \
      || [[ -n "$(git status --porcelain -- ":(literal)$target")" ]]; then
      echo "gardé (non suivi par Git ou modifié) : $target"; kept=$((kept + 1)); continue
    fi
    rm -f -- "$target"
  else
    if grep -Fx -- "$target" >/dev/null <<< "$pending"; then
      echo "gardé (changement en attente) : $target"; kept=$((kept + 1)); continue
    fi
    if ! "$tf_cmd" delete "$target" >/dev/null 2>&1; then
      echo "gardé (tf delete en échec, fichier inconnu du serveur ?) : $target"; kept=$((kept + 1)); continue
    fi
    # Certains clients laissent le fichier sur le disque quand il n'est pas en lecture seule.
    [[ ! -e "$target" ]] || { echo "gardé sur le disque après tf delete : $target"; kept=$((kept + 1)); continue; }
  fi
  removed=$((removed + 1))
  # Dossiers devenus vides ; un dossier qui contient encore un fichier du projet reste.
  rmdir -p -- "$(dirname "$target")" 2>/dev/null || true
done
echo "$removed fichier(s) supprimé(s), $kept gardé(s)."
[[ "$kept" -eq 0 ]]
