---
decision: sha256:288fd5ef7e16e0c08308923cd58107759b7970ac16dbd77d4f023156df408446
decision_ref: .docs/frames/2026-12-20-barriere-obligatoire-au-commit.md#D2
reviewer: codex
verdict: défavorable
source: adverse-review
mode: decision
crossed: yes
model: gpt-5.6-sol
effort: high
duration_s: 74
---
## Objection

La justification de C contient deux erreurs. Une branche à un seul commit change bien de régime : sa relecture passe du commit à l’envoi (`.docs/frames/2026-12-20-barriere-obligatoire-au-commit.md:445-453`). De plus, `git push --no-verify` n’échappe pas pareil aux trois options : avec A, relecture et suite ont déjà été exigées au commit ; avec B, la relecture l’a déjà été. C est donc seule à perdre les deux contrôles lors de ce simple contournement (`.docs/frames/2026-12-20-barriere-obligatoire-au-commit.md:455-460`).

Les chiffres qui portent la recommandation restent à vérifier : leur source est explicitement hors dépôt et seuls 12 commits ont été comparés avec les fonctions du dépôt (`.docs/frames/2026-12-20-barriere-obligatoire-au-commit.md:40-45`).

## Coût si la décision est fausse

Avec C, un commit ordinaire non relu suivi d’un envoi avec `--no-verify` est publié sans relecture ni suite. A aurait déjà contrôlé les deux ; B aurait au moins contrôlé la relecture. Autre risque : la « branche entière » n’a pas de base définie. Le hook reçoit le dépôt distant et les références envoyées (`.githooks/pre-push:5-8`), tandis que l’empreinte exige une base et une tête (`.ai/scripts/delta-fingerprint.sh:9-13`, `.ai/scripts/delta-fingerprint.sh:70-72`). Sans règle pour une branche nouvelle, une branche envoyée plusieurs fois ou une cible autre que la branche par défaut, le contrôle peut relire la mauvaise plage.

## Meilleur argument contre la recommandation

L’option absente est un B renforcé : relecture refusante au commit, nouvelle vérification de toute la plage à l’envoi pour rattraper rebase, cherry-pick ou contournement, et suite complète seulement à l’envoi. Le hook de commit calcule déjà la preuve et se contente aujourd’hui d’avertir (`.githooks/commit-msg:7-18`) ; ce choix préserve donc la garantie « au commit » sans répéter la suite coûteuse. Son vrai coût est d’imposer une relecture aux commits d’étape.

Sources : fichiers cités ci-dessus. Aucun test lancé. Lecture terminée.

VERDICT: défavorable