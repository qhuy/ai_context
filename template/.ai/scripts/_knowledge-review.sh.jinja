#!/bin/bash
# _knowledge-review.sh — Relecture et incohérences ouvertes d'une référence
# (capacité aic-shell/knowledge-reference-review, contrat
# core/aic-shell-knowledge-reference-review). Lit le corps d'une fiche
# reference ou contract, jamais son frontmatter ; ne modifie rien.
# Consommateurs : features-search.sh (champ `review`) et knowledge.sh
# (check-links, problème `stale_divergence`).

# Calcul depuis le corps, jamais stocké :
# - relue : une ligne « - AAAA-MM-JJ : règle relue par <auteur> — <preuve> »
#   (ou « <auteur>, <preuve> ») dans la section « ## Historique / décisions »,
#   auteur et preuve non vides ; la plus récente fait foi ;
# - relecture croisée : une ligne « - AAAA-MM-JJ : relecture croisée par
#   <relecteur> — <preuve> » (mêmes séparateurs et exigences), dans la même
#   section ; la plus récente fait foi. Elle ne vaut que par son rapport
#   (premier texte entre accents graves, `cross_proof_path`), rangé dans
#   <dossier de la fiche>/<id>/review/, dont l'en-tête porte `reviewer:` et
#   `verdict:` (go ou go avec réserves), annoncé à l'identique par la ligne,
#   dont le relecteur de la ligne et celui de l'en-tête (`reviewer:`, qui
#   fait foi) sont du même fournisseur,
#   et dont le relecteur est d'un autre fournisseur que le modèle extracteur
#   (ligne « - AAAA-MM-JJ : règle extraite du code par <modèle> ») ; sinon
#   `cross_review_problem` dit pourquoi (voir knowledge_reference_review_json) ;
# - validation (core/feature-reference-lifecycle-accuracy) : une ligne
#   « - AAAA-MM-JJ : règle validée, à implémenter, par <validateur> —
#   `<id>/review/<date>-validation.md` » dans la même section ; la plus
#   récente fait foi. Elle ne vaut que par son fichier, confiné dans
#   <dossier de la fiche>/<id>/review/, dont l'en-tête porte
#   `kind: validation`, `validator:`, `decision:` et `reference_sha256:`
#   (empreinte actuelle de la règle), et dont le validateur (ligne et
#   en-tête) n'est pas un modèle (même table de fournisseurs que la
#   relecture croisée) ; sinon `validation_problem` dit pourquoi :
#   absente, entete_incomplet, empreinte_differente, validateur_modele
#   (voir knowledge_validation_problem). Le statut `planned` n'est jamais
#   pris pour une validation : seule la trace compte ;
# - bandeau : la ligne « > Règle décrite d'après le code, non relue par le
#   métier. » avant la première section « ## » ;
# - incohérences ouvertes : lignes du tableau de la section
#   « ## Incohérences ouvertes » (en-tête et séparateur exclus), avec les
#   liens feature:// qu'elles citent ; `issues_section` dit si la section
#   existe.
# Les blocs de code clôturés (```` ``` ```` ou `~~~`, fermés par une clôture du
# même caractère au moins aussi longue), les blocs de code indentés (quatre
# espaces ou une tabulation) et les commentaires HTML sont ignorés : seul
# compte ce qui reste visible une fois le document rendu. Sortie JSON sur une
# ligne : {reviewed, reviewed_at, reviewed_by, cross_review_present,
# cross_review_problem, cross_reviewed, cross_reviewed_at, cross_reviewed_by,
# cross_verdict, cross_proof_path, extracted_by, validation_present,
# validated, validated_at, validated_by, validation_path, validation_problem,
# banner, issues_section, rule_state, open_issues, issues: [{id, uris}]}.
# `rule_state` vaut vrai quand le corps déclare un état de relecture (bandeau,
# relecture, relecture croisée, validation ou section des incohérences) :
# c'est ce qui distingue un contrat portant une règle métier d'un contrat
# technique.
# Blocs de code délimités, fonction awk partagée par ce lecteur et par
# features-search.sh --rules (core/rule-reference-search) :
# md_fence_line(<ligne>) rend 1 quand la ligne ouvre ou ferme un bloc et tient
# l'état global md_fence (1 dans un bloc), 0 sinon. Une clôture admet au plus
# trois espaces d'indentation ; elle ferme le bloc si elle reprend le même
# caractère (accent grave ou tilde), au moins aussi longue que l'ouverture,
# sans texte après elle. L'appelant remet md_fence à 0 avant chaque fichier.
KNOWLEDGE_MD_FENCE_AWK='
  function md_fence_line(line,   i, c, n, rest) {
    i = 0
    while (i < 3 && substr(line, 1, 1) == " ") { line = substr(line, 2); i++ }
    c = substr(line, 1, 1)
    if (c != "`" && c != "~") return 0
    n = 0; while (substr(line, n + 1, 1) == c) n++
    if (n < 3) return 0
    if (!md_fence) { md_fence = 1; md_fc = c; md_fn = n; return 1 }
    rest = substr(line, n + 1); sub(/^[ \t]+/, "", rest); sub(/[ \t]+$/, "", rest)
    if (c == md_fc && n >= md_fn && rest == "") { md_fence = 0; return 1 }
    return 0
  }
'
KNOWLEDGE_REVIEW_AWK="$KNOWLEDGE_MD_FENCE_AWK"'
  function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
  # signed(<texte après le préfixe>) : auteur avant « — » ou la première
  # virgule, preuve après ; rend l auteur, ou "" si auteur ou preuve manque.
  function signed(a,   q, s, e) {
    q = index(a, " — "); s = length(" — ")
    if (q == 0) { q = index(a, ","); s = 1 }
    if (q == 0) return ""
    e = trim(substr(a, q + s)); a = trim(substr(a, 1, q - 1))
    gsub(/^[.;:,]+|[.;:,]+$/, "", e)
    if (a == "" || trim(e) == "") return ""
    proof = e
    return a
  }
  # provider(<nom>) : premier mot, en minuscules, sans ponctuation.
  function provider(n) { n = tolower(trim(n)); sub(/[^a-z0-9_-].*$/, "", n); return n }
  # verdict(<preuve>) : « go », « go avec réserves », « blocked » ou "",
  # selon le texte qui suit « verdict » ; le mot doit être suivi d une fin de
  # ligne, d une espace ou d une ponctuation.
  function verdict(e,   l, v) {
    l = tolower(e); v = index(l, "verdict ")
    if (v == 0) return ""
    l = substr(l, v + 8)
    if (bounded(l, "go avec réserves")) return "go avec réserves"
    if (bounded(l, "blocked")) return "blocked"
    if (bounded(l, "go")) return "go"
    return ""
  }
  function bounded(l, w,   n, c) {
    n = length(w)
    if (substr(l, 1, n) != w) return 0
    c = substr(l, n + 1, 1)
    return (c == "" || c ~ /[ .,;:()]/)
  }
  NR == 1 && $0 == "---" { fm = 1; next }
  fm == 1 { if ($0 == "---") fm = 0; next }
  # Commentaires HTML (hors bloc de code) : leur contenu est invisible une
  # fois le document rendu, il ne compte jamais.
  !md_fence && incomment {
    q = index($0, "-->")
    if (q == 0) next
    $0 = substr($0, q + 3); incomment = 0
  }
  !md_fence {
    while ((q = index($0, "<!--")) > 0) {
      rest = substr($0, q + 4); e = index(rest, "-->")
      if (e > 0) $0 = substr($0, 1, q - 1) substr(rest, e + 3)
      else { $0 = substr($0, 1, q - 1); incomment = 1 }
    }
  }
  # Bloc de code indenté (quatre espaces ou une tabulation), hors bloc
  # clôturé : ni bandeau, ni section, ni signature, ni ligne de tableau
  # visibles, et jamais une clôture (testé avant elle).
  !md_fence && /^(    |\t)/ { next }
  # Bloc de code délimité : fonction partagée md_fence_line.
  md_fence_line($0) { next }
  md_fence { next }
  /^## / { sec = trim(substr($0, 4)); seen_sec = 1; header = 0
           if (sec == "Incohérences ouvertes") isec = 1
           next }
  !seen_sec && trim($0) == "> Règle décrite d'"'"'après le code, non relue par le métier." { banner = 1; next }
  # Révision du code lue, déclarée une fois dans le corps visible :
  # « Révision du code lue : <révision> » (en tête de ligne ou d une puce).
  sec != "Historique / décisions" && rev == "" && $0 ~ /^(- )?Révision du code lue : / {
    v = $0; sub(/^(- )?Révision du code lue : /, "", v); gsub(/`/, "", v)
    v = trim(v); sub(/[.;]+$/, "", v); rev = v
  }
  sec == "Historique / décisions" && $0 ~ /^- [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] : / {
    d = substr($0, 3, 10)
    if (index($0, " : règle relue par ") == 13) {
      a = signed(substr($0, 13 + length(" : règle relue par ")))
      if (a != "" && d >= rd) {
        rd = d; ra = a; rp = ""
        if (match(proof, /`[^`]+`/)) rp = substr(proof, RSTART + 1, RLENGTH - 2)
      }
    } else if (index($0, " : relecture croisée par ") == 13) {
      a = signed(substr($0, 13 + length(" : relecture croisée par ")))
      if (a != "" && d >= xd) {
        xd = d; xa = a; xv = verdict(proof); xp = ""
        if (match(proof, /`[^`]+`/)) xp = substr(proof, RSTART + 1, RLENGTH - 2)
      }
    } else if (index($0, " : règle validée, à implémenter, par ") == 13) {
      a = signed(substr($0, 13 + length(" : règle validée, à implémenter, par ")))
      if (a != "" && d >= vd) {
        vd = d; va = a; vp = ""
        if (match(proof, /`[^`]+`/)) vp = substr(proof, RSTART + 1, RLENGTH - 2)
      }
    } else if (index($0, " : règle extraite du code par ") == 13) {
      a = substr($0, 13 + length(" : règle extraite du code par "))
      q = index(a, " — "); if (q == 0) q = index(a, ",")
      if (q > 0) a = substr(a, 1, q - 1)
      a = trim(a); sub(/[.;]+$/, "", a)
      # La plus récente en date fait foi ; deux extracteurs différents à la
      # même date la plus récente rendent la provenance ambiguë.
      if (a != "") {
        if (d > exd) { exd = d; ex = a; exa = 0 }
        else if (d == exd && a != ex) exa = 1
      }
    }
    next
  }
  sec == "Incohérences ouvertes" && $0 ~ /^[ \t]*\|/ {
    if (!header) { header = 1; next }
    if ($0 ~ /^[ \t]*\|[ \t:|-]*$/) next
    n = split($0, cells, "|")
    filled = 0
    for (i = 2; i < n; i++) if (trim(cells[i]) != "") filled = 1
    if (!filled) next
    id = trim(cells[2]); gsub(/`/, "", id)
    uris = ""; rest = $0
    while (match(rest, /feature:\/\/[a-z0-9][a-z0-9._\/-]*[a-z0-9]/)) {
      uris = uris (uris == "" ? "" : " ") substr(rest, RSTART, RLENGTH)
      rest = substr(rest, RSTART + RLENGTH)
    }
    printf "issue\t%s\t%s\n", id, uris
    next
  }
  END {
    if (rd != "") printf "reviewed\t%s\t%s\t%s\n", rd, ra, rp
    if (rev != "") printf "revision\t%s\n", rev
    if (xd != "") printf "cross\t%s\t%s\t%s\t%s\n", xd, xa, xv, xp
    if (ex != "") printf "extracted\t%s\t%d\n", ex, exa
    if (vd != "") printf "validation\t%s\t%s\t%s\n", vd, va, vp
    printf "flags\t%d\t%d\n", banner, isec
  }
'

# Empreinte de la règle relue : corps de la fiche sans le frontmatter, sans le
# bandeau « non relue », sans les sections « Historique / décisions » (où
# s'écrivent signatures et relectures), « Incohérences ouvertes » (où une
# campagne inscrit les cas que le code ne tranche pas) et « Copies remplacées »
# (trace des copies que le code contredisait). Toute autre modification de la
# règle change l'empreinte et périme les rapports qui la citent.
KNOWLEDGE_FINGERPRINT_AWK='
  { sub(/\r$/, "") }
  NR == 1 && $0 == "---" { fm = 1; next }
  fm == 1 { if ($0 == "---") fm = 0; next }
  /^## / { h = substr($0, 4); sub(/^[ \t]+/, "", h); sub(/[ \t]+$/, "", h)
           skip = (h == "Historique / décisions" || h == "Incohérences ouvertes" || h == "Copies remplacées") }
  skip { next }
  { t = $0; sub(/^[ \t]+/, "", t); sub(/[ \t]+$/, "", t) }
  t == "> Règle décrite d'"'"'après le code, non relue par le métier." { next }
  { print }
'

# knowledge_reference_fingerprint <fiche> : empreinte sha256 (hexadécimal) de
# la règle ; code 1 sans sortie si la fiche est illisible ou si aucun outil
# sha256 (shasum, sha256sum, openssl) n'est disponible.
knowledge_reference_fingerprint() {
  local body
  [[ -f "$1" && -r "$1" ]] || return 1
  body="$(awk "$KNOWLEDGE_FINGERPRINT_AWK" "$1")" || return 1
  if command -v shasum >/dev/null 2>&1; then
    printf '%s\n' "$body" | shasum -a 256 | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then
    printf '%s\n' "$body" | sha256sum | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    printf '%s\n' "$body" | openssl dgst -sha256 | awk '{print $NF}'
  else
    return 1
  fi
}

# knowledge_review_provider <nom> : fournisseur canonique d'un modèle ou
# d'un relecteur (premier mot, minuscules, reconnu par son préfixe) :
# claude, openai, google, sinon le mot lui-même.
knowledge_review_provider() {
  local w
  w="$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]' | sed -E 's/^[[:space:]]+//; s/[^a-z0-9_-].*$//')"
  case "$w" in
    # Préfixes : une variante datée ou versionnée (`claude-3-5-sonnet`,
    # `gpt5`, `gemini-2-5-pro`) reste rattachée à son fournisseur.
    claude*|anthropic*|opus*|sonnet*|haiku*|fable*) echo claude ;;
    codex*|openai*|chatgpt*|gpt*|o[0-9]*) echo openai ;;
    gemini*|google*|bard*) echo google ;;
    *) echo "$w" ;;
  esac
}

# knowledge_review_report_field <rapport> <clé> : valeur d'une clé de premier
# niveau de l'en-tête YAML du rapport, guillemets retirés ; vide si absente.
knowledge_review_report_field() {
  awk -v k="$2" '
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { exit }
    index($0, k ":") == 1 { v = substr($0, length(k) + 2); sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v)
      if (v ~ /^".*"$/) v = substr(v, 2, length(v) - 2)
      else if (v ~ /^\047.*\047$/) { v = substr(v, 2, length(v) - 2); gsub(/\047\047/, "\047", v) }
      print v; exit }
  ' "$1" 2>/dev/null
}

# knowledge_review_report_scalar <rapport> <clé> : valeur d'une clé de
# l'en-tête lue au format strict, ou code 1 sans sortie. En-tête en liste
# blanche : fermé par `---`, chaque ligne non vide et hors commentaire est
# `clé: valeur` avec une clé en minuscules, chiffres ou `_`, sans guillemets
# ni espace avant les deux-points ; une seule occurrence de la clé ; une chaîne simple sans guillemets, ou entre
# guillemets doubles ou simples sans antislash ni guillemet doublé ; un
# commentaire final ; au moins une lettre ou un chiffre ASCII. Refusés :
# null (null, Null, NULL, ~, y compris entre guillemets), étiquette `!`,
# collection, bloc, alias, ancre, élément de liste, échappement, deux-points suivi d'une espace ou d'une tabulation dans
# une valeur nue, chaîne vide ou d'espaces. Le YAML n'est pas décodé : tout
# ce qui demanderait un décodage est refusé plutôt qu'interprété.
knowledge_review_report_scalar() {
  LC_ALL=C awk -v k="$2" '
    BEGIN { n = 0; bad = 0; closed = 0 }
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { closed = 1; exit }
    $0 ~ /^[ \t]*$/ || $0 ~ /^#/ { next }
    $0 !~ /^[a-z0-9_]+:([ \t]|$)/ { bad = 1; exit }
    index($0, k ":") == 1 { n++; raw = substr($0, length(k) + 2) }
    END {
      if (!closed || bad || n != 1) exit 1
      v = raw; sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v)
      q = substr(v, 1, 1)
      if (q == "\"" || q == "\047") {
        rest = substr(v, 2); e = index(rest, q); if (e == 0) exit 1
        val = substr(rest, 1, e - 1); tail = substr(rest, e + 1)
        if (tail != "" && tail !~ /^[ \t]+#/) exit 1
      } else {
        if (v ~ /^#/) exit 1
        sub(/[ \t]+#.*$/, "", v); val = v
        if (val ~ /^[!&*|>%@`,?:#"\047{}]/ || substr(val, 1, 1) == "[" || substr(val, 1, 1) == "]") exit 1
        if (val ~ /^-([ \t]|$)/ || val ~ /:[ \t]/ || val ~ /:$/) exit 1
      }
      if (index(val, "\\") > 0) exit 1
      sub(/^[ \t]+/, "", val); sub(/[ \t]+$/, "", val)
      if (val ~ /^(null|Null|NULL|~)$/ || val !~ /[A-Za-z0-9]/) exit 1
      print val; exit 0
    }
  ' "$1" 2>/dev/null
}

# knowledge_review_report_path <fiche> <chemin cité> : chemin du rapport
# confiné dans <dossier de la fiche>/<id>/review/, ou vide. Chemin exact :
# relatif, sans « .. », soit `<id>/review/<rapport>` depuis le dossier de la
# fiche, soit le même dossier écrit depuis la racine du dépôt (premier parent
# qui contient `.ai/`) ; jamais un autre dossier, ni par lien symbolique.
knowledge_review_report_path() {
  local file="$1" proof="$2" id dir root report="" canon
  id="$(basename "$file" .md)"; dir="$(dirname "$file")"
  if [[ -n "$proof" && "$proof" != /* && "/$proof/" != */../* && "$proof" == *.md ]]; then
    if [[ "$proof" == "$id/review/"* && "${proof#"$id/review/"}" != */* ]]; then
      report="$dir/$proof"
    else
      root="$(cd "$dir" 2>/dev/null && pwd -P)"
      while [[ -n "$root" && "$root" != "/" && ! -d "$root/.ai" ]]; do root="$(dirname "$root")"; done
      if [[ -n "$root" && -d "$root/.ai" && -d "$dir/$id/review" \
            && "$(cd "$dir/$id/review" && pwd -P)" == "$(cd "$(dirname "$root/$proof")" 2>/dev/null && pwd -P)" ]]; then
        report="$root/$proof"
      fi
    fi
  fi
  # Confinement physique : un rapport lien symbolique, ou un dossier
  # `<id>/review` qui pointe ailleurs, ne vaut jamais preuve.
  if [[ -n "$report" && ( -e "$report" || -L "$report" || -d "$(dirname "$report")" ) ]]; then
    canon="$(cd "$dir" 2>/dev/null && pwd -P)/$id/review"
    if [[ -L "$report" ]] \
        || [[ "$(cd "$(dirname "$report")" 2>/dev/null && pwd -P)" != "$canon" ]]; then
      report=""
    fi
  fi
  printf '%s' "$report"
}

# knowledge_review_report_problem <fiche> <chemin cité> <verdict annoncé|""> \
#   <relecteur annoncé|""> <extracteur|""> <révision de la fiche|""> <empreinte> :
# motif qui invalide le rapport de vérification, ou rien s'il est valide.
# Exigences communes à la signature métier et à la relecture croisée : rapport
# confiné, en-tête `reviewer:` et `verdict:` (go ou go avec réserves),
# `revision:` égale à la révision déclarée par la fiche, `production:`
# `identique` ou `différente` (révision comparée à la production),
# `reference_sha256:` égale à l'empreinte actuelle de la règle, relecteur d'un
# autre fournisseur que l'extracteur ; si `production: différente`,
# `production_incoherence:` nomme une incohérence ouverte de la fiche ; corps
# avec une section « ## Éléments vérifiés » qui cite au moins une source
# `<fichier>:<ligne>` ; extracteur déclaré et sans ambiguïté (la ligne la plus
# récente en date fait foi). La relecture croisée exige en plus le même
# verdict et le même fournisseur de relecteur que sa ligne ; la signature ne
# les annonce pas (verdict et relecteur vides). Arguments 8 et 9 : extraction
# ambiguë (0|1), identifiants des incohérences ouvertes séparés par des espaces.
# knowledge_review_report_has_elements <rapport> : vrai si le corps du rapport
# porte une section « ## Éléments vérifiés » dont au moins une ligne cite une
# source de code entre accents graves, sous la forme `<fichier>:<ligne>`.
knowledge_review_report_has_elements() {
  awk '
    NR == 1 && $0 == "---" { fm = 1; next }
    fm == 1 { if ($0 == "---") fm = 0; next }
    /^## / { h = substr($0, 4); sub(/[ \t]+$/, "", h); sec = (h == "Éléments vérifiés"); next }
    sec && $0 ~ /`[^`]+:[0-9]+(-[0-9]+)?`/ { found = 1; exit }
    END { exit(found ? 0 : 1) }
  ' "$1" 2>/dev/null
}

knowledge_review_report_problem() {
  local file="$1" proof="$2" line_v="$3" line_r="$4" ex="$5" rev="$6" fp="$7"
  local amb="${8:-0}" issues="${9:-}"
  local report rr rv rrev rprod rfp rpi pr pe
  [[ -n "$proof" ]] || { echo preuve_absente; return 0; }
  report="$(knowledge_review_report_path "$file" "$proof")"
  [[ -n "$report" ]] || { echo preuve_hors_dossier; return 0; }
  [[ -f "$report" ]] || { echo preuve_absente; return 0; }
  rr="$(knowledge_review_report_field "$report" reviewer)"
  rv="$(knowledge_review_report_field "$report" verdict | LC_ALL=C tr '[:upper:]' '[:lower:]')"
  rrev="$(knowledge_review_report_field "$report" revision)"
  rprod="$(knowledge_review_report_field "$report" production | LC_ALL=C tr '[:upper:]' '[:lower:]')"
  rfp="$(knowledge_review_report_field "$report" reference_sha256 | LC_ALL=C tr '[:upper:]' '[:lower:]')"
  rpi="$(knowledge_review_report_field "$report" production_incoherence)"
  if [[ -z "$rr" || -z "$rv" ]]; then echo preuve_sans_entete
  elif [[ "$rv" != "go" && "$rv" != "go avec réserves" ]]; then echo verdict
  elif [[ -n "$line_v" && "$line_v" != "$rv" ]] || [[ "$line_v" == "-" ]]; then echo preuve_contredit
  elif [[ -n "$line_r" && "$(knowledge_review_provider "$line_r")" != "$(knowledge_review_provider "$rr")" ]]; then
    echo relecteur_contredit
  elif [[ -z "$rev" || -z "$rrev" ]]; then echo revision_absente
  elif [[ "$rrev" != "$rev" ]]; then echo revision_differente
  elif [[ "$rprod" != "identique" && "$rprod" != "différente" ]]; then echo production_non_comparee
  elif [[ -z "$rfp" || "$rfp" != "$fp" ]]; then echo empreinte_differente
  elif [[ "$rprod" == "différente" && ( -z "$rpi" || " $issues " != *" $rpi "* ) ]]; then
    echo production_ecart_absent
  elif ! knowledge_review_report_has_elements "$report"; then echo rapport_sans_elements
  elif [[ "$amb" == 1 ]]; then echo extracteur_ambigu
  elif [[ -z "$ex" ]]; then echo extracteur_inconnu
  else
    pr="$(knowledge_review_provider "$rr")"; pe="$(knowledge_review_provider "$ex")"
    if [[ -z "$pr" || -z "$pe" ]]; then echo fournisseur_inconnu
    elif [[ "$pr" == "$pe" ]]; then echo meme_modele
    fi
  fi
  return 0
}

# knowledge_review_is_model <nom> : vrai si le nom désigne un modèle (même
# table de fournisseurs que la relecture croisée : claude, openai, google).
knowledge_review_is_model() {
  case "$(knowledge_review_provider "$1")" in
    claude|openai|google) return 0 ;;
    *) return 1 ;;
  esac
}

# knowledge_validation_problem <fiche> <chemin cité> <validateur de la ligne>
#   <empreinte> : motif qui invalide la trace de validation d'une règle
#   planned, ou rien si elle est valide. Motifs, dans cet ordre : absente
#   (chemin vide, hors de <id>/review/ ou fichier introuvable),
#   entete_incomplet (`kind: validation` ou `reference_sha256:` manquant,
#   `validator:` ou `decision:` absent ou hors format strict, voir
#   knowledge_review_report_scalar), empreinte_differente (règle modifiée
#   depuis la validation), validateur_modele (validateur de l'en-tête ou de
#   la ligne reconnu comme un modèle). La forme est contrôlée, pas la
#   justesse : celui qui valide répond de la décision.
knowledge_validation_problem() {
  local file="$1" proof="$2" line_v="$3" fp="$4" report kind validator decision rfp
  [[ -n "$proof" ]] || { echo absente; return 0; }
  report="$(knowledge_review_report_path "$file" "$proof")"
  [[ -n "$report" && -f "$report" ]] || { echo absente; return 0; }
  kind="$(knowledge_review_report_scalar "$report" kind)" || kind=""
  validator="$(knowledge_review_report_scalar "$report" validator)" || validator=""
  decision="$(knowledge_review_report_scalar "$report" decision)" || decision=""
  rfp="$(knowledge_review_report_scalar "$report" reference_sha256 | LC_ALL=C tr '[:upper:]' '[:lower:]')"
  if [[ "$kind" != "validation" || -z "$validator" || -z "$decision" || -z "$rfp" ]]; then echo entete_incomplet
  elif [[ "$rfp" != "$fp" ]]; then echo empreinte_differente
  elif knowledge_review_is_model "$validator" || { [[ -n "$line_v" ]] && knowledge_review_is_model "$line_v"; }; then
    echo validateur_modele
  fi
  return 0
}

knowledge_reference_review_json() {
  local file="$1" base raw fp="" ex amb ids rev xp rp xb xv rpb="" xpb="" vpb=""
  [[ -e "$file" && ! -r "$file" ]] && return 1
  [[ -f "$file" ]] || { printf '%s\n' '{"review_present":false,"review_problem":null,"reviewed":false,"reviewed_at":null,"reviewed_by":null,"review_proof_path":null,"revision":null,"cross_review_present":false,"cross_review_problem":null,"cross_reviewed":false,"cross_reviewed_at":null,"cross_reviewed_by":null,"cross_verdict":null,"cross_proof_path":null,"extracted_by":null,"extraction_ambiguous":false,"validation_present":false,"validated":false,"validated_at":null,"validated_by":null,"validation_path":null,"validation_problem":"absente","banner":false,"issues_section":false,"rule_state":false,"open_issues":0,"issues":[]}'; return 0; }
  raw="$(awk "$KNOWLEDGE_REVIEW_AWK" "$file")" || return 1
  base="$(printf '%s' "$raw" | jq -Rsc '
    split("\n") | map(select(length > 0) | split("\t")) as $rows
    | ([$rows[] | select(.[0] == "reviewed")] | first) as $r
    | ([$rows[] | select(.[0] == "cross")] | first) as $x
    | ([$rows[] | select(.[0] == "extracted")] | first) as $ex
    | ([$rows[] | select(.[0] == "revision")] | first) as $rev
    | ([$rows[] | select(.[0] == "validation")] | first) as $v
    | ([$rows[] | select(.[0] == "flags")] | first // ["flags", "0", "0"]) as $f
    | [$rows[] | select(.[0] == "issue")
        | {id: .[1], uris: ((.[2] // "") | split(" ") | map(select(length > 0)))}] as $issues
    | {review_present: ($r != null), review_problem: null, reviewed: false,
       reviewed_at: ($r[1] // null), reviewed_by: ($r[2] // null),
       review_proof_path: (if $r == null or ($r[3] // "") == "" then null else $r[3] end),
       revision: ($rev[1] // null),
       cross_review_present: ($x != null), cross_review_problem: null, cross_reviewed: false,
       cross_reviewed_at: ($x[1] // null), cross_reviewed_by: ($x[2] // null),
       cross_verdict: (if $x == null or ($x[3] // "") == "" then null else $x[3] end),
       cross_proof_path: (if $x == null or ($x[4] // "") == "" then null else $x[4] end),
       extracted_by: ($ex[1] // null), extraction_ambiguous: (($ex[2] // "0") == "1"),
       validation_present: ($v != null), validated: false,
       validated_at: ($v[1] // null), validated_by: ($v[2] // null),
       validation_path: (if $v == null or ($v[3] // "") == "" then null else $v[3] end),
       validation_problem: (if $v == null then "absente" else null end),
       banner: ($f[1] == "1"), issues_section: ($f[2] == "1"),
       open_issues: ($issues | length), issues: $issues}
    | .rule_state = (.banner or .review_present or .cross_review_present or .validation_present or .issues_section)')" || return 1
  if jq -e '.review_present or .cross_review_present' >/dev/null <<<"$base"; then
    # Une signature ou une relecture croisée ne vaut que par son rapport de
    # vérification (voir knowledge_review_report_problem).
    fp="$(knowledge_reference_fingerprint "$file")" || return 1
    ex="$(jq -r '.extracted_by // ""' <<<"$base")"
    amb="$(jq -r 'if .extraction_ambiguous then 1 else 0 end' <<<"$base")"
    ids="$(jq -r '[.issues[].id] | join(" ")' <<<"$base")"
    rev="$(jq -r '.revision // ""' <<<"$base")"
    if jq -e '.review_present' >/dev/null <<<"$base"; then
      rp="$(jq -r '.review_proof_path // ""' <<<"$base")"
      rpb="$(knowledge_review_report_problem "$file" "$rp" "" "" "$ex" "$rev" "$fp" "$amb" "$ids")"
    fi
    if jq -e '.cross_review_present' >/dev/null <<<"$base"; then
      xp="$(jq -r '.cross_proof_path // ""' <<<"$base")"
      xv="$(jq -r '.cross_verdict // "-"' <<<"$base")"
      xb="$(jq -r '.cross_reviewed_by // ""' <<<"$base")"
      xpb="$(knowledge_review_report_problem "$file" "$xp" "$xv" "${xb:--}" "$ex" "$rev" "$fp" "$amb" "$ids")"
    fi
    base="$(jq -c --arg rpb "$rpb" --arg xpb "$xpb" '
      (if .review_present then .review_problem = (if $rpb == "" then null else $rpb end)
         | .reviewed = ($rpb == "") else . end)
      | (if .cross_review_present then .cross_review_problem = (if $xpb == "" then null else $xpb end)
         | .cross_reviewed = ($xpb == "") else . end)' <<<"$base")" || return 1
  fi
  if jq -e '.validation_present' >/dev/null <<<"$base"; then
    [[ -n "$fp" ]] || fp="$(knowledge_reference_fingerprint "$file")" || return 1
    vpb="$(knowledge_validation_problem "$file" "$(jq -r '.validation_path // ""' <<<"$base")" \
      "$(jq -r '.validated_by // ""' <<<"$base")" "$fp")"
    base="$(jq -c --arg vpb "$vpb" '
      .validation_problem = (if $vpb == "" then null else $vpb end) | .validated = ($vpb == "")' <<<"$base")" || return 1
  fi
  printf '%s\n' "$base"
}
