# Formulations de remplacement des skills

> Le kit n'a pas de skills. Voici cinq demandes en langage naturel, une par étape du flux.
> Adaptées au fil rouge « limite journalière de dépense par utilisateur ».
> Chaque formulation insiste sur la vérification, pas la confiance.
> Copiez-les telles quelles, puis adaptez.

---

## 1. Cadrer

> Insister sur le doute avant le code.

« Avant d'écrire du code, cadre cette demande : ajouter une limite journalière de dépense par utilisateur dans `app/payments.py`. Challenge la demande : quels sont les cas où ce serait une mauvaise idée ? Liste les impacts, propose un scope et dis-moi ce qui manque. Pose une seule question à la fois, avec ta recommandation. N'écris aucun code. »

## 2. Documenter la feature

> Insister sur la preuve que la fiche couvre le bon fichier.

« Lance `bash scripts/aic.sh document-feature app/payments.py`. Si aucune fiche ne couvre ce fichier, crée `.docs/features/back/payments-daily-limit.md` sur le modèle de `orders-total.md`, avec `touches` sur `app/payments.py` et `tests/test_payments.py`, `progress.resume_hint` et un contrat en trois phrases. Montre-moi la fiche et **vérifie que les chemins dans `touches:` correspondent bien aux fichiers réels du projet** avant d'aller plus loin. »

## 3. Implémenter

> Insister sur les étiquettes prouvé/hypothèse et le HANDOFF.

« Implémente la limite journalière dans `app/payments.py` et ses tests, dans le scope back uniquement. Si tu dois toucher autre chose, arrête-toi et écris un HANDOFF. **Chaque affirmation sur le comportement doit citer une commande lancée ou un fichier et une ligne, sinon écris Hypothèse ou À vérifier.** Ajoute une entrée datée au worklog de la fiche. »

## 4. Relire

> Insister sur la vérification manuelle, pas automatique.

« Relis le diff ciblé avec `git diff --stat` puis fichier par fichier. Dis-moi les risques, la fiche feature impactée et la documentation manquante éventuelle, puis lance `bash scripts/aic.sh check-freshness`. **Ne te fie pas au résultat du script seul : relis aussi les fichiers modifiés toi-même.** Donne ton verdict d'abord. »

## 5. Livrer

> Insister sur l'accord humain avant le commit.

« Applique `.ai/quality-gate.md` : lance les tests, **cite le résultat exact (nom des tests, nombre de passes/échecs)**, donne la décision d'impact documentaire A, B ou C en une phrase, puis propose un message de commit en français au format `feat: ...`. **Ne commite pas sans mon accord écrit.** »
