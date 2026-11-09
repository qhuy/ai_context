# Point 4 — Comment marche un script de vérification

> Support de démonstration. Un seul script est expliqué à fond, celui qui refuse un commit. Les autres fonctionnent sur le même modèle.
> Durée : trente minutes, dont dix de démonstration.

---

## 1. Trois choses à savoir avant d'ouvrir un script

- Les scripts d'ai_context sont en **shell Bash**, pas en Python. Ils n'utilisent que `git`, `jq` et `awk`, présents sur tout poste de développeur. Rien à installer.
- Il n'y a **aucune intelligence artificielle** dedans. Un script lit des fichiers, compare des listes, et répond. Même entrée, même réponse, à chaque fois. C'est pour ça qu'on peut lui confier le rôle de gate : on ne négocie pas avec lui.
- Ils sont **testés**. Les scripts qui bloquent (fraîcheur, preuve de revue, non-régression, revue adverse) ont chacun leurs tests, lancés en intégration continue.

> **Question au groupe** : qu'est-ce qu'un script peut vérifier, et qu'est-ce qu'il ne pourra jamais vérifier ? Réponse attendue : il vérifie qu'un fichier est présent, modifié, listé. Il ne vérifie pas que son contenu est vrai.

---

## 2. Le modèle commun

Tous les scripts font la même chose en trois temps :

```text
   ENTRÉE                        TRAITEMENT                      SORTIE
   ce que git sait               lire l'index des fiches         un code de retour pour git
   (fichiers modifiés)           (l'en-tête de chaque fiche,     (0 : passe, 1 : refusé)
                                  compilé en un seul JSON)
   ce que l'outil IA envoie                                       ou du texte pour l'agent
   (quel fichier, quelle         chercher quelles fiches          (le rappel, la fiche)
    session)                     couvrent quels fichiers
```

L'**index des fiches** est la pièce centrale : un fichier JSON reconstruit depuis les en-têtes de toutes les fiches (identifiant, statut, fichiers couverts, dépendances). Les scripts lisent cet index au lieu de rouvrir toutes les fiches à chaque appel.

---

## 3. L'exemple : le script qui refuse un commit

C'est celui que tout le monde rencontre. Il s'appelle `check-feature-freshness.sh` et il est lancé par le hook git `commit-msg` à chaque commit, quel que soit l'outil.

**Ce qu'il reçoit** : la liste des fichiers que git s'apprête à commiter.

**Ce qu'il fait**, en quatre étapes :

1. Il met de côté les fichiers de documentation (fiches et worklogs) de cette liste.
2. Pour chaque autre fichier, il cherche dans l'index la fiche qui le couvre par sa ligne `touches:`.
3. Pour chaque fiche trouvée, il vérifie que la fiche elle-même, ou son worklog, est aussi dans la liste des fichiers commités.
4. Si ce n'est pas le cas, il écrit la raison et se termine avec le code 1. Git lit ce code et annule le commit.

**Ce qu'il ne fait pas** : lire le contenu de la fiche. Il vérifie que la documentation a été touchée, pas qu'elle dit vrai. C'est une limite à connaître, pas un défaut.

```bash
# À lancer avant un commit pour voir ce que le hook dira
bash .ai/scripts/check-feature-freshness.sh --staged --strict
```

---

## 4. Le même script en vingt lignes

Le vrai script fait plus de cinq cents lignes parce qu'il gère aussi TFVC, les motifs de chemins et l'historique. Le kit de démo en contient une version réduite qui fait exactement le même raisonnement. À projeter et à lire ligne à ligne :

```bash
cmd_check_freshness() {
  staged="$(git diff --cached --name-only)"              # 1. ce que git va commiter
  [ -z "$staged" ] && { echo "Rien à vérifier."; return 0; }

  for fiche in $(list_cards); do                          # 2. pour chaque fiche du projet…
    worklog="${fiche%.md}.worklog.md"
    if echo "$staged" | grep -qx -e "$fiche" -e "$worklog"; then
      continue                                            # 3. …la fiche ou son worklog est dans
    fi                                                    #    le commit : rien à dire

    for f in $staged; do                                  # 4. sinon, pour chaque fichier commité…
      if card_covers "$fiche" "$f"; then                  # 5. …couvert par cette fiche ?
        echo "REFUSÉ : $f est couvert par $fiche, mais ni la fiche ni son worklog ne sont dans le commit."
        bad=1                                             # 6. on refuse
      fi
    done
  done
  return "${bad:-0}"                                      # 7. 0 : git continue ; 1 : git annule
}
```

`card_covers` lit la liste `touches:` dans l'en-tête de la fiche et compare avec le chemin du fichier. Rien d'autre.

**Démonstration (10 min)**, dans le kit :

1. Modifier `app/orders.py`, puis `git add app/orders.py`.
2. Lancer `bash scripts/aic.sh check-freshness`. Lire le refus.
3. Ajouter une ligne datée au worklog de la fiche, `git add` du worklog, relancer. Lire le passage.
4. Faire `git commit` : le hook installé lance le même contrôle tout seul.

---

## 5. Quand un contrôle refuse : trois gestes

1. **Lire le message.** Il nomme le fichier refusé et la fiche attendue.
2. **Retrouver la fiche** : `bash .ai/scripts/features-for-path.sh <fichier>`. C'est elle qu'il faut mettre à jour, ou son worklog.
3. **Ne pas contourner.** `git commit --no-verify` existe. Il laisse dans le dépôt une documentation qui ne dit plus la vérité, et quelqu'un la croira plus tard.

---

## Pour aller plus loin (formateur)

Les trois autres scripts du cycle d'un tour suivent le même modèle :

| Script | Quand | Entrée | Sortie |
|---|---|---|---|
| Rappel de début de tour | à chaque message | le texte des règles, l'index | du texte pour l'agent |
| Fiche avant édition | avant que l'agent écrive un fichier | le chemin visé, l'identifiant de session | la fiche (une fois par session), puis un rappel d'une ligne |
| Gate de fin de tour | quand l'agent a fini sa réponse | tous les fichiers modifiés | « bloquer » avec la raison, ou rien |

Sources : `.ai/scripts/check-feature-freshness.sh` (en-tête et fonctions `staged_has_doc_for_feature`, `run_staged_check`) ; `check-commit-features.sh` ligne 219 ; `docs/formations/demo-kit/scripts/aic.sh` (`cmd_check_freshness`, `card_covers`) ; `ls .ai/scripts` (68 scripts `.sh`) ; `tests/unit/` (97 tests, 37 dédiés par nom).
