# Kit de démonstration — version très dégradée du protocole ai_context

Ce kit est un mini-projet autonome, écrit à la main pour la formation d'une journée. Il permet de rejouer les ateliers sans installer le vrai outil : un petit code Python (bibliothèque standard uniquement), une couche d'instructions pour l'agent, deux fiches de suivi, un script de quelques dizaines de lignes et un seul hook git.

## Copier le kit hors du dépôt

```bash
cp -r demo-kit ~/mon-bac-a-sable
cd ~/mon-bac-a-sable
git init
git add -A && git commit -m "chore: état initial"
bash install.sh
python3 -m unittest discover -s tests
```

Résultat attendu pour les tests : six tests, un seul échec, `test_total_with_discounts`. C'est volontaire.

## Ce qui est volontairement dégradé

Par rapport à ce que décrit la formation pour le vrai ai_context, le kit n'a :

- aucun skill `aic-*` : chaque étape du flux se demande en langage naturel, avec les formulations de `prompts-demo.md` ;
- aucune injection automatique : l'agent ne reçoit pas la fiche avant d'éditer, c'est à lui (ou à vous) de lancer `bash scripts/aic.sh document-feature <chemin>` ;
- aucun worklog automatique : le worklog s'écrit à la main ;
- un seul hook git, `commit-msg`, qui lance le contrôle de fraîcheur ;
- un seul scope (`back`), un frontmatter réduit et un script `aic.sh` à trois commandes.

Ce qui est conservé fidèlement dans l'esprit, d'après la formation : un point d'entrée unique pour l'agent, une fiche par comportement avec la liste `touches:`, un worklog, et un commit refusé quand un fichier couvert change sans que la fiche ou son worklog bouge.

## Contenu

| Fichier | Rôle |
|---|---|
| `AGENTS.md`, `CLAUDE.md` | Les cinq règles, et le fichier de redirection vers elles |
| `.ai/index.md`, `.ai/quality-gate.md` | Quoi lire au démarrage, et la liste de contrôle avant « terminé » |
| `.docs/features/back/` | La fiche `orders-total` et son worklog |
| `scripts/aic.sh` | `status`, `document-feature <chemin>`, `check-freshness` |
| `hooks/commit-msg`, `install.sh` | Le hook et son installation |
| `prompts-demo.md` | Les cinq formulations qui remplacent les skills |

## Rejouer les ateliers

### Atelier 2 — installation, lecture et bug des remises

1. Copiez le kit, lancez `git init`, un commit initial, puis `bash install.sh`.
2. Vérifiez le hook : `ls -l .git/hooks/commit-msg` doit montrer un fichier exécutable.
3. Ouvrez `.ai/index.md` et répondez par écrit : « quel fichier je charge pour coder dans les paiements ? » (réponse attendue : la fiche couvrant `app/payments.py`, qui n'existe pas encore, donc `AGENTS.md` et la quality gate au moment de livrer) et « et pour savoir si c'est prêt à livrer ? » (`.ai/quality-gate.md`).
4. Lancez `bash scripts/aic.sh status` et commentez la sortie : une seule fiche, `orders-total`, phase `implementation`.
5. Lancez `bash scripts/aic.sh document-feature app/payments.py` : le script répond qu'aucune fiche ne couvre le fichier. Créez ensuite la fiche des paiements (voir atelier 4) puis relancez la commande pour la retrouver.

### Atelier 3 — fil rouge « limite journalière de dépense par utilisateur »

1. Cadrer, documenter, implémenter, relire, livrer : utilisez dans l'ordre les formulations de `prompts-demo.md`.
2. La fiche pour les paiements n'existe pas : le participant la crée en copiant `orders-total.md` vers `.docs/features/back/payments-daily-limit.md`, avec `touches` sur `app/payments.py` et `tests/test_payments.py`.
3. Blocage volontaire du commit : modifiez `app/payments.py` à la main, faites `git add app/payments.py`, puis `git commit -m "feat: limite journalière"`. Le hook refuse et affiche le message. Ajoutez une entrée datée au worklog `payments-daily-limit.worklog.md`, faites `git add` dessus, et recommencez : le commit passe.
4. Si vous avez créé la fiche dans le même commit que le code, elle compte comme fiche modifiée et le commit passe aussitôt. Pour provoquer le blocage, committez d'abord la fiche seule.
5. Pour la relecture et la livraison, appliquez `.ai/quality-gate.md` : tests, décision d'impact A, B ou C, commit en français.

### Suite de l'atelier 2 — le bug des remises

1. Lancez les tests : un échec, `test_total_with_discounts`.
2. Demandez à l'agent la correction avec la demande bien formée de l'annexe B de la formation (objectif, scope back, contraintes, critère de terminé, consigne HANDOFF).
3. Le correctif attendu est dans `order_total` de `app/orders.py` : appliquer `line_total` à chaque ligne, quelle que soit la taille de la commande.
4. Le commit du correctif touche `app/orders.py`, couvert par `orders-total` : ajoutez une entrée au worklog, sinon le hook refuse.
5. Pour l'exercice d'étiquetage, utilisez `docs/formations/formateur/reponses-agent/atelier-1-reponses-agent.md` (cette réponse cite des lignes de ce kit : si vous modifiez le code, les numéros de ligne changent).

## Limites à dire honnêtement aux participants

Le script du kit est une réécriture minimale : il lit un frontmatter simple, ne gère ni `touches_shared` ni les dépendances, et un hook peut toujours être contourné avec `git commit --no-verify`.

**Ce qu'il faut rappeler aux devs :**
- Le hook bloque, mais se contourne → la confiance finale est humaine
- Le script vérifie la présence de la doc, pas sa qualité
- L'agent peut créer une fiche incorrecte et passer le hook
- C'est un bac à sable : le vrai ai_context a les mêmes limites, amplifiées
