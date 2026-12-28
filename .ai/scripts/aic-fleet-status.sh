#!/bin/bash
# aic-fleet-status.sh — État du parc : version d'AI Context installée dans chaque
# projet, et écart avec la dernière version publiée du modèle.
#
# Source-only : outillage mainteneur du repo ai_context lui-même (suivre le
# déploiement d'une publication dans ses projets), pas rendu aux consommateurs.
# Volontairement absent de la surface publique `aic.sh`.
#
# Usage :
#   bash .ai/scripts/aic-fleet-status.sh [--root <dossier>]... [--source <dépôt du modèle>]
#                                        [--branch <projet>=<branche>]... [--target <tag>]
#                                        [--match <motif>] [--format text|tsv] [--help]
#
# Options :
#   --root     Dossier dont les sous-dossiers DIRECTS sont des projets. Répétable.
#              À défaut : variable d'environnement AIC_FLEET_ROOT (plusieurs
#              dossiers séparés par « : »). Sans aucun dossier : usage + code 2.
#   --source   Dépôt Git du modèle d'où lire la dernière version (premier tag
#              `v*` par ordre de version décroissant). Défaut : racine Git du
#              dépôt qui contient ce script. Sans tag : « inconnue ».
#   --branch   <projet>=<branche> : branche distante à lire pour ce projet, sans le
#              préfixe `origin/`, refusé s'il est présent, et nom de branche valide
#              (ex. ticketing.apps=source ; `main~1` refusé). Répétable. À défaut :
#              variable AIC_FLEET_BRANCHES (liste `projet=branche` séparée par des
#              virgules), lue pour les projets sans option ; l'option l'emporte.
#              Sans indication, la branche est devinée (voir Contrat). Branche
#              indiquée introuvable : état explicite, aucune commande, aucun repli.
#              Valeur vide ou format invalide : code 2.
#   --target   Version visée : tag `v*` du dépôt source qui remplace « dernière
#              version » (écart et commandes visent ce tag). Tag absent : code 2.
#   --match    Motif cherché dans `_src_path` de `.copier-answers.yml` pour
#              reconnaître un projet AI Context. Défaut : ai_context.
#   --format   text (défaut, tableau lisible + lignes d'aide) ou tsv (en-tête puis
#              une ligne par projet, tabulations, sans aide : format stable pour
#              les tests).
#
# Contrat :
#   - LECTURE SEULE stricte : jamais de fetch, pull, checkout, copier ni écriture
#     de fichier. La version installée est lue par `git show <branche>:.copier-answers.yml`
#     (jamais depuis la copie de travail). Branche lue : celle indiquée pour le
#     projet (--branch, sinon AIC_FLEET_BRANCHES), sinon cible de
#     refs/remotes/origin/HEAD, sinon origin/main, origin/master, origin/develop,
#     sinon HEAD (« branche locale »). Le « dernier fetch » indique la fraîcheur
#     de cette lecture : sans fetch récent, la version lue peut être périmée.
#   - Projets reconnus : dépôt Git AUTONOME (la racine de travail de Git est le
#     sous-dossier lui-même, pas un dépôt parent) dont le fichier de réponses
#     Copier pointe vers le modèle ; dossier non autonome ou non Git avec un tel
#     fichier propre => « non lisible » ; le reste est ignoré silencieusement.
#   - Aucun here-document ni here-string (fichiers temporaires sous Bash 3.2) :
#     les boucles sont alimentées par substitution de processus.
#   - `copier update` exige une copie de travail propre : les lignes d'aide le
#     rappellent quand elle ne l'est pas.
#   - Une commande `copier update` n'est proposée que si la copie de travail est
#     lisible, sur une branche dont l'amont est exactement la branche lue ET dont
#     HEAD est le même commit que cette branche (mode branche locale : inchangé) ;
#     sinon une ligne d'information (branche courante ≠ branche lue, HEAD
#     détaché, branche en avance / en retard / divergente, état inconnu)
#     remplace la commande. Le tsv porte la branche
#     courante en dernière colonne et « état inconnu » si git status échoue.
#   - Codes de sortie : 0 dans tous les cas (un projet illisible n'est jamais
#     bloquant), sauf 2 pour un usage invalide (aucun dossier, argument inconnu,
#     --branch mal formé, --target introuvable).
#   - Les listes AIC_FLEET_ROOT et AIC_FLEET_BRANCHES sont découpées avec
#     l'expansion des motifs désactivée : `*`, `?` et `[` restent littéraux.
#   - Compatible Bash 3.2 (macOS) : pas de tableau associatif, pas de mapfile.

set -euo pipefail

# Usage sans here-document : Bash 3.2 crée un fichier temporaire pour chaque
# here-document, ce qui contredit le contrat « aucune écriture ».
usage() {
  echo "Usage : bash .ai/scripts/aic-fleet-status.sh [--root <dossier>]... [--source <dépôt du modèle>]"
  echo "                                             [--branch <projet>=<branche>]... [--target <tag>]"
  echo "                                             [--match <motif>] [--format text|tsv] [--help]"
  echo "  --root    dossier contenant les projets (répétable) ; défaut : AIC_FLEET_ROOT (séparateur « : »)"
  echo "  --source  dépôt Git du modèle (défaut : dépôt de ce script) ; dernière version = premier tag v*"
  echo "  --branch  projet=branche à lire (sans origin/, répétable) ; défaut : AIC_FLEET_BRANCHES (virgules)"
  echo "  --target  version visée (tag v* du dépôt source) à la place de la dernière"
  echo "  --match   motif cherché dans _src_path de .copier-answers.yml (défaut : ai_context)"
  echo "  --format  text (défaut) ou tsv"
  echo "Lecture seule : aucun fetch, aucune écriture."
}

roots=""
source_repo=""
match="ai_context"
format="text"
target_opt=""
branch_opts=""
branch_env=""

add_root() {
  if [[ -z "$roots" ]]; then
    roots="$1"
  else
    roots="$roots"$'\n'"$1"
  fi
}

# split_list <séparateur> <liste> <fonction> : appelle la fonction pour chaque
# élément non vide. L'expansion des motifs est désactivée pendant le découpage
# (un `*` dans un nom resterait sinon élargi), puis l'état précédent est rétabli.
split_list() {
  local sep="$1" list="$2" cb="$3" old_ifs="$IFS" had_f=0 item
  case "$-" in *f*) had_f=1 ;; esac
  set -f
  IFS="$sep"
  # shellcheck disable=SC2086 # découpage volontaire sur le séparateur
  set -- $list
  IFS="$old_ifs"
  [[ "$had_f" -eq 1 ]] || set +f
  for item in "$@"; do
    if [[ -n "$item" ]]; then
      "$cb" "$item"
    fi
  done
  return 0
}

# check_branch_spec <valeur> <origine> : sort avec le code 2 si la valeur n'est
# pas de la forme « projet=branche » (projet et branche non vides), si la branche
# commence par `origin/` (le préfixe est ajouté ici) ou n'est pas un nom de branche
# valide (`main~1`, `main^{commit}`, `@{-1}` désignent un commit, pas une branche).
check_branch_spec() {
  local spec="$1" origin="$2" branch why=""
  case "$spec" in
    ?*=?*)
      branch="${spec#*=}"
      case "$branch" in
        origin/*) why="la branche s'écrit sans le préfixe origin/" ;;
        *"@{"*|-*) why="nom de branche invalide" ;;
        *) git check-ref-format --branch "$branch" >/dev/null 2>&1 || why="nom de branche invalide" ;;
      esac
      [[ -z "$why" ]] && return 0
      echo "$origin : $why (« $spec »)" >&2
      usage >&2
      exit 2
      ;;
  esac
  echo "$origin attend projet=branche (projet et branche non vides) : « $spec »" >&2
  usage >&2
  exit 2
}

add_branch_opt() {
  check_branch_spec "$1" "--branch"
  if [[ -z "$branch_opts" ]]; then
    branch_opts="$1"
  else
    branch_opts="$branch_opts"$'\n'"$1"
  fi
}

# shellcheck disable=SC2329 # appelée indirectement par split_list
add_branch_env() {
  check_branch_spec "$1" "AIC_FLEET_BRANCHES"
  if [[ -z "$branch_env" ]]; then
    branch_env="$1"
  else
    branch_env="$branch_env"$'\n'"$1"
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --root)
      [[ $# -ge 2 ]] || { echo "--root attend un dossier" >&2; usage >&2; exit 2; }
      add_root "$2"; shift 2 ;;
    --source)
      [[ $# -ge 2 ]] || { echo "--source attend un dépôt" >&2; usage >&2; exit 2; }
      source_repo="$2"; shift 2 ;;
    --branch)
      [[ $# -ge 2 ]] || { echo "--branch attend projet=branche" >&2; usage >&2; exit 2; }
      add_branch_opt "$2"; shift 2 ;;
    --target)
      [[ $# -ge 2 ]] || { echo "--target attend un tag" >&2; usage >&2; exit 2; }
      [[ -n "$2" ]] || { echo "--target attend un tag non vide" >&2; usage >&2; exit 2; }
      target_opt="$2"; shift 2 ;;
    --match)
      [[ $# -ge 2 ]] || { echo "--match attend un motif" >&2; usage >&2; exit 2; }
      # Un motif vide reconnaîtrait tout projet Copier, quel que soit son modèle.
      [[ -n "$2" ]] || { echo "--match attend un motif non vide" >&2; usage >&2; exit 2; }
      match="$2"; shift 2 ;;
    --format)
      [[ $# -ge 2 ]] || { echo "--format attend text ou tsv" >&2; usage >&2; exit 2; }
      format="$2"; shift 2 ;;
    -h|--help)
      usage; exit 0 ;;
    *)
      echo "Argument inconnu: $1" >&2
      usage >&2
      exit 2 ;;
  esac
done

case "$format" in
  text|tsv) ;;
  *) echo "Format inconnu: $format (attendu : text ou tsv)" >&2; exit 2 ;;
esac

if [[ -z "$roots" && -n "${AIC_FLEET_ROOT:-}" ]]; then
  split_list ':' "$AIC_FLEET_ROOT" add_root
fi

if [[ -n "${AIC_FLEET_BRANCHES:-}" ]]; then
  split_list ',' "$AIC_FLEET_BRANCHES" add_branch_env
fi

if [[ -z "$roots" ]]; then
  echo "Aucun dossier de projets : utiliser --root <dossier> ou AIC_FLEET_ROOT." >&2
  usage >&2
  exit 2
fi

# ── Dernière version publiée du modèle ──────────────────────────────────────
if [[ -z "$source_repo" ]]; then
  source_repo="$(git -C "$(dirname "$0")" rev-parse --show-toplevel 2>/dev/null || true)"
fi

tags_desc=""
tags_asc=""
if [[ -n "$source_repo" ]]; then
  tags_desc="$(git -C "$source_repo" tag --list 'v*' --sort=-v:refname 2>/dev/null || true)"
  tags_asc="$(git -C "$source_repo" tag --list 'v*' --sort=v:refname 2>/dev/null || true)"
fi
latest="$(printf '%s\n' "$tags_desc" | sed -n '1p')"
all_tags_asc="$tags_asc"
if [[ -n "$target_opt" ]]; then
  if ! printf '%s\n' "$tags_asc" | grep -xF -- "$target_opt" >/dev/null; then
    echo "Version visée introuvable : tag « $target_opt » absent des tags v* du dépôt source (${source_repo:-aucun dépôt source})." >&2
    exit 2
  fi
  latest="$target_opt"
  # Les versions postérieures à la cible ne comptent pas dans l'écart.
  tags_asc="$(printf '%s\n' "$tags_asc" | awk -v t="$target_opt" '!done { print } $0 == t { done = 1 }')"
fi
latest_label="${latest:-inconnue}"

# ── Utilitaires ─────────────────────────────────────────────────────────────

# yaml_field <contenu> <clé> : valeur d'une clé de premier niveau, sans guillemets.
yaml_field() {
  printf '%s\n' "$1" \
    | sed -n "s/^$2:[[:space:]]*//p" \
    | sed -n '1p' \
    | sed -e 's/\r$//' -e 's/[[:space:]]*$//' -e "s/^[\"']//" -e "s/[\"']\$//"
}

# is_aic_answers <contenu> : succès si _src_path contient le motif.
is_aic_answers() {
  local src
  src="$(yaml_field "$1" "_src_path")"
  case "$src" in
    *"$match"*) return 0 ;;
    *) return 1 ;;
  esac
}

# file_date <fichier> : date AAAA-MM-JJ de modification, « jamais » si absent.
file_date() {
  local f="$1" d=""
  if [[ ! -e "$f" ]]; then
    echo "jamais"
    return 0
  fi
  d="$(stat -f %Sm -t %Y-%m-%d "$f" 2>/dev/null || true)"
  case "$d" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
    *)
      d="$(stat -c %y "$f" 2>/dev/null | cut -c1-10 || true)"
      case "$d" in
        [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
        *) d="$(date -r "$f" +%Y-%m-%d 2>/dev/null || true)" ;;
      esac
      ;;
  esac
  echo "${d:-inconnu}"
}

# is_standalone_repo <dossier> : succès si le dossier est lui-même la racine de
# travail d'un dépôt Git (et non un sous-dossier ordinaire d'un dépôt parent).
is_standalone_repo() {
  local d="$1" top phys top_phys
  top="$(git -C "$d" rev-parse --show-toplevel 2>/dev/null || true)"
  [[ -n "$top" ]] || return 1
  phys="$(cd "$d" && pwd -P)" || return 1
  top_phys="$(cd "$top" && pwd -P)" || return 1
  [[ "$phys" == "$top_phys" ]]
}

# read_branch <dépôt> : affiche « <réf>\t<étiquette> » de la branche à lire.
read_branch() {
  local d="$1" ref="" cand
  ref="$(git -C "$d" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || true)"
  if [[ -n "$ref" ]] && git -C "$d" rev-parse --verify -q "$ref^{commit}" >/dev/null 2>&1; then
    printf '%s\t%s\n' "$ref" "$ref"
    return 0
  fi
  for cand in origin/main origin/master origin/develop; do
    if git -C "$d" rev-parse --verify -q "$cand^{commit}" >/dev/null 2>&1; then
      printf '%s\t%s\n' "$cand" "$cand"
      return 0
    fi
  done
  printf '%s\t%s\n' "HEAD" "branche locale"
}

# lookup_branch <projet> : branche indiquée (--branch, sinon AIC_FLEET_BRANCHES) ;
# échoue sans rien afficher si aucune. À liste égale, la dernière entrée l'emporte.
lookup_branch() {
  local name="$1" list line found="" hit=1
  for list in "$branch_opts" "$branch_env"; do
    [[ -n "$list" ]] || continue
    while IFS= read -r line; do
      if [[ "${line%%=*}" == "$name" ]]; then
        found="${line#*=}"
        hit=0
      fi
    done < <(printf '%s\n' "$list")
    if [[ "$hit" -eq 0 ]]; then
      printf '%s\n' "$found"
      return 0
    fi
  done
  return 1
}

rows=""
help_lines=""

add_row() {
  local line
  line="$(printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s' "$1" "$2" "$3" "$4" "$5" "$6" "$7" "$8")"
  if [[ -z "$rows" ]]; then
    rows="$line"
  else
    rows="$rows"$'\n'"$line"
  fi
}

add_help() {
  if [[ -z "$help_lines" ]]; then
    help_lines="$1"
  else
    help_lines="$help_lines"$'\n'"$1"
  fi
}

# process_project <chemin absolu du projet>
process_project() {
  local d="$1" name answers branch_info ref label override missing installed gap newer dirty work fetch_path fetch_date qd qt st_out st_rc cur upstream target blocker counts ahead behind
  name="$(basename "$d")"

  if is_standalone_repo "$d"; then
    override="$(lookup_branch "$name" || true)"
    missing=0
    if [[ -n "$override" ]]; then
      # Branche imposée : jamais de repli sur une autre branche si elle manque.
      ref="origin/$override"
      label="$ref"
      if ! git -C "$d" rev-parse --verify -q "$ref^{commit}" >/dev/null 2>&1; then
        missing=1
      fi
    else
      branch_info="$(read_branch "$d")"
      ref="${branch_info%%$'\t'*}"
      label="${branch_info#*$'\t'}"
    fi

    if [[ "$missing" -eq 1 ]]; then
      # Branche absente : le projet est reconnu par la branche devinée, à défaut
      # par le fichier de la copie de travail (reconnaissance seule, aucune version lue).
      branch_info="$(read_branch "$d")"
      answers="$(MSYS2_ARG_CONV_EXCL="${branch_info%%$'\t'*}:" git -C "$d" show "${branch_info%%$'\t'*}:.copier-answers.yml" 2>/dev/null || true)"
      [[ -n "$answers" ]] || answers="$(cat "$d/.copier-answers.yml" 2>/dev/null || true)"
      is_aic_answers "$answers" || return 0
      installed="-"
      gap="branche $ref introuvable"
      newer=""
    else
      answers="$(MSYS2_ARG_CONV_EXCL="$ref:" git -C "$d" show "$ref:.copier-answers.yml" 2>/dev/null || true)"
      [[ -n "$answers" ]] || return 0
      is_aic_answers "$answers" || return 0

      installed="$(yaml_field "$answers" "_commit")"

      if [[ -z "$installed" ]]; then
        gap="version inconnue du modèle"
        installed="inconnue"
        newer=""
      elif [[ -n "$latest" && "$installed" == "$latest" ]]; then
        gap="à jour"
        newer=""
      elif printf '%s\n' "$tags_asc" | grep -xF -- "$installed" >/dev/null; then
        newer="$(printf '%s\n' "$tags_asc" | awk -v v="$installed" 'f { n++ } $0 == v { f = 1 } END { print n + 0 }')"
        gap="$newer version(s) de retard"
      elif [[ -n "$target_opt" ]] && printf '%s\n' "$all_tags_asc" | grep -xF -- "$installed" >/dev/null; then
        gap="en avance sur la version visée"
        newer=""
      else
        gap="version inconnue du modèle"
        newer=""
      fi
    fi

    # État de la copie : sortie ET code retour de git status capturés ; un échec
    # n'est jamais présenté comme « propre ».
    st_rc=0
    st_out="$(git --no-optional-locks -C "$d" status --porcelain 2>/dev/null)" || st_rc=$?
    dirty=0
    if [[ "$st_rc" -ne 0 ]]; then
      work="état inconnu"
      dirty=""
    elif [[ -z "$st_out" ]]; then
      work="propre"
    else
      dirty="$(printf '%s\n' "$st_out" | wc -l | tr -d ' ')"
      work="$dirty modification(s)"
    fi

    # Branche courante : `copier update` agit sur la copie de travail, pas sur la
    # branche distante lue.
    cur="$(git -C "$d" symbolic-ref -q --short HEAD 2>/dev/null || true)"
    upstream=""
    if [[ -n "$cur" ]]; then
      upstream="$(git -C "$d" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || true)"
    fi

    fetch_path="$(git -C "$d" rev-parse --git-path FETCH_HEAD 2>/dev/null || true)"
    if [[ -z "$fetch_path" ]]; then
      fetch_date="jamais"
    else
      case "$fetch_path" in
        /*|[A-Za-z]:/*) ;;
        *) fetch_path="$d/$fetch_path" ;;
      esac
      fetch_date="$(file_date "$fetch_path")"
    fi

    add_row "$name" "$label" "$installed" "$latest_label" "$gap" "$work" "$fetch_date" "${cur:-HEAD détaché}"

    if [[ "$missing" -eq 1 ]]; then
      add_help "  $name : branche $ref introuvable — vérifier le nom de la branche ou lancer un fetch ; aucune commande proposée"
    fi

    if [[ -n "$newer" && -n "$latest" ]]; then
      # Une commande n'est proposée que si elle agit bien sur ce qui a été lu :
      # copie de travail lisible, sur une branche qui suit la branche lue.
      blocker=""
      target="${ref#*/}"
      if [[ "$st_rc" -ne 0 ]]; then
        blocker="état de la copie de travail inconnu (git status a échoué), aucune commande proposée"
      elif [[ -z "$cur" ]]; then
        if [[ "$ref" == "HEAD" ]]; then
          blocker="copie de travail en HEAD détaché — se placer sur une branche avant de mettre à jour"
        else
          blocker="copie de travail en HEAD détaché, pas sur $ref — se placer sur $target avant de mettre à jour"
        fi
      elif [[ "$ref" != "HEAD" && "$upstream" != "$ref" ]]; then
        blocker="copie de travail sur $cur, pas sur $ref — se placer sur $target avant de mettre à jour"
      elif [[ "$ref" != "HEAD" ]] \
        && [[ "$(git -C "$d" rev-parse HEAD 2>/dev/null || true)" != "$(git -C "$d" rev-parse "$ref" 2>/dev/null || true)" ]]; then
        # La branche locale n'est pas au niveau de la branche lue : son
        # .copier-answers.yml peut différer de celui qui a servi au diagnostic.
        counts="$(git -C "$d" rev-list --left-right --count "HEAD...$ref" 2>/dev/null || true)"
        ahead="${counts%%[[:space:]]*}"
        behind="${counts##*[[:space:]]}"
        if [[ -z "$counts" ]]; then
          blocker="branche $cur différente de $ref — synchroniser avant de mettre à jour"
        elif [[ "$behind" -eq 0 ]]; then
          blocker="branche $cur en avance par rapport à $ref — synchroniser avant de mettre à jour"
        elif [[ "$ahead" -eq 0 ]]; then
          blocker="branche $cur en retard par rapport à $ref — synchroniser avant de mettre à jour"
        else
          blocker="branche $cur divergente par rapport à $ref — synchroniser avant de mettre à jour"
        fi
      fi

      if [[ -n "$blocker" ]]; then
        add_help "  $name : $blocker"
      else
        # Chemin et tag échappés séparément : la ligne reste collable dans un shell.
        qd="$(printf '%q' "$d")"
        qt="$(printf '%q' "$latest")"
        if [[ "$dirty" -eq 0 ]]; then
          add_help "  cd $qd && copier update --trust --vcs-ref=$qt"
        else
          add_help "  cd $qd && copier update --trust --vcs-ref=$qt  # copie de travail à nettoyer d'abord"
        fi
      fi
    fi
  elif [[ -f "$d/.copier-answers.yml" ]]; then
    answers="$(cat "$d/.copier-answers.yml" 2>/dev/null || true)"
    is_aic_answers "$answers" || return 0
    add_row "$name" "-" "-" "$latest_label" "non lisible (pas un dépôt Git)" "-" "-" "-"
  fi
  return 0
}

# ── Parcours des racines (sous-dossiers directs, triés par nom) ─────────────
while IFS= read -r root; do
  [[ -n "$root" ]] || continue
  if [[ ! -d "$root" ]]; then
    echo "Dossier introuvable, ignoré : $root" >&2
    continue
  fi
  abs_root="$(cd "$root" && pwd)"
  while IFS= read -r d; do
    [[ -n "$d" ]] || continue
    case "$(basename "$d")" in
      .*) continue ;;
    esac
    process_project "$d" || true
  done < <(find "$abs_root" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | LC_ALL=C sort)
done < <(printf '%s\n' "$roots")

# ── Restitution ─────────────────────────────────────────────────────────────
header="$(printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s' "projet" "branche lue" "installée" "dernière" "écart" "copie de travail" "dernier fetch" "branche courante")"

if [[ "$format" == "tsv" ]]; then
  printf '%s\n' "$header"
  [[ -z "$rows" ]] || printf '%s\n' "$rows"
  exit 0
fi

if [[ -n "$target_opt" ]]; then
  echo "═══ État du parc AI Context — version visée : $latest_label ═══"
else
  echo "═══ État du parc AI Context — dernière version publiée : $latest_label ═══"
fi
echo
if [[ -z "$rows" ]]; then
  echo "Aucun projet AI Context trouvé (motif « $match » dans _src_path)."
  exit 0
fi

if command -v column >/dev/null 2>&1; then
  printf '%s\n%s\n' "$header" "$rows" | column -t -s "$(printf '\t')"
else
  printf '%s\n%s\n' "$header" "$rows"
fi

echo
echo "Lecture sur la branche distante telle qu'au dernier fetch (aucun fetch lancé ici) :"
echo "un « dernier fetch » ancien peut masquer une mise à jour déjà faite ailleurs."
if [[ -n "$help_lines" ]]; then
  echo
  echo "Pour rattraper (copier update exige une copie de travail propre) :"
  printf '%s\n' "$help_lines"
fi
exit 0
