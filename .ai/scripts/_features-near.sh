#!/bin/bash
# _features-near.sh — Fiches proches d'un texte libre (core/feature-intent-retrieval).
#
# Complète la recherche stricte de features-search.sh, qui exige la moitié des
# mots dans un même champ : ici chaque mot compte selon sa rareté dans le projet
# (formule BM25), sur le titre, l'identifiant, les mots-clés et le « Résumé ».
# Résultat à confirmer par une lecture, jamais une preuve.
#
# Lib sourcée, sans dépendance à _lib.sh. Un jq et un awk, quel que soit le
# nombre de fiches : appelée par un hook de tour (délai 5 s).

# features_near <index> <racine> <texte> <limite> [statuts JSON] [mots minimum]
# Une ligne par fiche, de la plus proche à la moins proche, champs séparés par
# une tabulation : clé, chemin, statut, titre, score, mots trouvés. Le score se lit
# en « mots rares trouvés dans le titre ou les mots-clés » : il reste comparable
# d'un projet à l'autre, quel que soit le nombre de fiches.
# [mots minimum] : nombre de mots différents à trouver ; ramené au nombre de mots
# utiles du texte s'il en contient moins.
features_near() {
  local index="$1" root="$2" text="$3" limit="$4" statuses="${5:-[]}" min_words="${6:-1}"
  jq -r --argjson statuses "$statuses" '
    .features[]
    | select($statuses == [] or (.status as $s | $statuses | index($s)))
    | [ (.scope + "/" + .id), (.path // ""), (.status // ""), (.title // "" | tostring),
        ([.id, (.keywords, .capabilities | if type == "array" then .[] else empty end | tostring)]
         | join(" ")) ]
    | @tsv
  ' "$index" 2>/dev/null \
    | AIC_NEAR_TEXT="$text" LC_ALL=C awk -F '\t' -v root="$root" -v limit="$limit" -v min_words="$min_words" '
      # Minuscules sans accent (octets UTF-8), le reste devient un espace.
      function fold(s) {
        if (s ~ /[\200-\377]/) {
          gsub(/\314[\200-\277]/, "", s)
          gsub(/\303[\200-\205\240-\245]/, "a", s)
          gsub(/\303[\207\247]/, "c", s)
          gsub(/\303[\210-\213\250-\253]/, "e", s)
          gsub(/\303[\214-\217\254-\257]/, "i", s)
          gsub(/\303[\221\261]/, "n", s)
          gsub(/\303[\222-\226\262-\266]/, "o", s)
          gsub(/\303[\231-\234\271-\274]/, "u", s)
          gsub(/\305[\222\223]/, "oe", s)
        }
        s = tolower(s)
        gsub(/[^a-z0-9]+/, " ", s)
        return s
      }
      # Racine approchée : pluriel, participe et noms en -ation ou -ement.
      function stem(w) {
        if (length(w) > 5) sub(/(ements?|ations?|ees?|es|er|s|e)$/, "", w)
        else sub(/s$/, "", w)
        return w
      }
      function count(s, weight, d,   parts, n, i, w) {
        n = split(fold(s), parts, " ")
        for (i = 1; i <= n; i++) {
          w = parts[i]
          if (length(w) < 2 || (w in stop)) continue
          w = stem(w)
          size[d] += weight
          if (w in query) tf[d, w] += weight
        }
      }
      # Texte de la section « Résumé », lu jusqu au titre suivant.
      function summary(path,   line, inside, text, lines) {
        while ((getline line < path) > 0 && ++lines < 400 && length(text) < 4000) {
          if (line ~ /^## /) { if (inside) break; inside = (line ~ /^## R\303\251sum\303\251/); continue }
          if (inside) text = text " " line
        }
        close(path)
        return text
      }
      BEGIN {
        n = split("le la les un une des du de au aux et ou ne pas ce cet cette ces dans sur sous pour par avec sans plus moins mais donc car que qui quoi quel quelle quand est sont etre se son sa ses leur leurs il elle ils elles on je tu nous vous moi toi me te mon ma mes ton ta tes notre nos votre vos en y a l d n s c qu j m t fait faire fais faut peux peut veux veut voudrais dois doit va vas ai as avoir avons comme si tout tous toute toutes meme lors alors aussi bien tres trop encore deja ici ca cela oui non ok merci stp svp bonjour go comment pourquoi the and for with that this from not was are have has how why when what can you please is it to of in be do", list, " ")
        for (i = 1; i <= n; i++) stop[list[i]] = 1
        n = split(fold(substr(ENVIRON["AIC_NEAR_TEXT"], 1, 4000)), list, " ")
        for (i = 1; i <= n; i++)
          if (length(list[i]) > 1 && !(list[i] in stop) && !(stem(list[i]) in query)) { query[stem(list[i])] = 1; words++ }
        if (min_words > words) min_words = words
      }
      # Entrée lue jusqu au bout même sans mot utile : jq ne doit pas écrire dans un tube fermé.
      words && NF >= 5 {
        docs++
        key[docs] = $1; file[docs] = $2; status[docs] = $3; title[docs] = $4
        count($4 " " $5, 3, docs)
        if ($2 != "") count(summary(root "/" $2), 1, docs)
        total += size[docs]
        for (w in query) if ((docs, w) in tf) df[w]++
      }
      END {
        if (!words || !docs || !total) exit
        unit = log(1 + (docs - 0.5) / 1.5) * 1.6
        for (d = 1; d <= docs; d++) {
          score = 0; found = 0
          for (w in query) if ((d, w) in tf) {
            found++
            score += log(1 + (docs - df[w] + 0.5) / (df[w] + 0.5)) * tf[d, w] * 2.2 \
              / (tf[d, w] + 1.2 * (0.25 + 0.75 * size[d] * docs / total))
          }
          if (found && found >= min_words)
            printf "%s\t%s\t%s\t%s\t%.3f\t%d\n", key[d], file[d], status[d], title[d], score / unit, found
        }
      }' \
    | LC_ALL=C sort -t $'\t' -k5,5nr -k1,1 | awk -v n="$limit" 'NR <= n'
}
