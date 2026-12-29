# Journal — core/aic-shell-windows-arguments

## 2026-12-27 — création

- Point de départ : contrôle Windows de la PR 107 (commit 8a15b08), 162 tests, 66 en échec.
- Défauts réels corrigés : arguments réécrits pour `jq` et `git` ; index donnés à `jq` par `<(…)` dans `knowledge.sh` ; `shasum` absent dans `adverse-review.sh` ; retour chariot de `jq` dans quatre scripts sans `_lib.sh`, dont `tfvc-checkin-guard.sh`, qui lisait « Bash » suivi d'un retour chariot et laissait passer un archivage TFVC sans contrôle ; variables réécrites dans `dev-batch.sh`.
- Les autres échecs venaient des tests ou de la machine : droits d'exécution absents, liens symboliques copiés, noms de fichiers interdits, fins de ligne CRLF au clonage.

## 2026-12-27 — boucle sans fin dans les hooks Git

- Constat : sous Windows, trois tests de commit et de livraison étaient arrêtés par leur limite de durée. Trace d'un passage sur GitHub : 30 000 tours de `_vcs_find_ai_root` en 500 s, tous sur `C:`.
- Cause : un hook lancé par git reçoit un `PWD` de la forme `C:/depot`. `dirname C:` rend `C:`, la condition d'arrêt `/` n'arrive jamais. La boucle ne démarre que si aucun `.ai/index.md` n'est trouvé en remontant.
- Correction dans `_vcs.sh` et son modèle : arrêt quand il ne reste plus de parent, sans programme lancé. Test ajouté à `test-vcs-provider.sh`.
- Boucles semblables vérifiées : `_knowledge-review.sh` part de `pwd -P`, donc d'un chemin POSIX ; `migrate-okf-indexes.sh` s'arrête à la racine du dépôt, qui préfixe toujours le chemin.

## 2026-12-27 — deuxième passage complet sous Windows

- `_knowledge.sh` et `modules.sh` : le retour chariot de fin de ligne restait dans `entrées+=("${ligne%$'\r'}")` ; sous Windows, bash efface ce caractère du motif quand il relit une liste entre parenthèses. Une liste de dépôts voisins aux fins de ligne Windows était refusée. Il est retiré dans une instruction à part.
- `dev-batch.sh` : `finish` comparait un chemin `C:/…` donné par git à un chemin `/c/…` donné par bash, et refusait donc toujours. Les deux sont maintenant écrits par bash. Un dossier de hooks `C:/…` est reconnu comme absolu.
- Même écart d'écriture corrigé dans `aic-fleet-status.sh` (date du dernier fetch) et `adverse-review.sh` (dossier temporaire placé dans le dépôt).
- `tests/lib/windows.sh` gagne une enveloppe `git` ; le corpus des règles métier charge ce fichier.
- `_lib.sh`, `_aic_abs_dir_to` : un chemin ou un dossier courant `C:/…`, reçu par tout hook lancé par git, était pris pour un chemin relatif. `_vcs.sh` semblait absent et sa version réduite servait : ni TFVC, ni modules. La traduction est laissée à `cd`.
- Même reconnaissance de `C:/…` dans `knowledge.sh`, `aic.sh`, `aic-dev-probe.sh` et `aic-dev-debate-loop.sh` (chemin du cockpit).
- `tests/lib/windows.sh` reprend les fonctions `jq` et `git` de `_lib.sh` ; le chemin du vrai programme vient de `type -P`.
- `_lib.sh`, `git` : le shell ne traduit pas un chemin qui contient une apostrophe ou un crochet ; il l'est maintenant par `cygpath`.
- `test-stop-turn-doc-gate.sh` suit ses processus par leur numéro, et non par leur ligne de commande, illisible sous Windows.
- Les deux fichiers de test propres à Windows sont rattachés à `quality/targeted-regression-coverage` : dans `touches_shared` seul, le contrôle de couverture les disait sans fiche, et une fiche de capacité ne peut porter que des scripts.
- Premier passage complet sous Windows (commit 92b65ea0) : 160 tests réussis sur 164, contre 96 sur 162 au départ. Échecs : un
  dossier nommé avec `*` (interdit sous Windows), un serveur de test sans `.exe`, un Docker sans conteneurs Linux, corrigés ; et
  le rappel des fiches sur 1 200 fiches, 3 s ou plus quand quatre tests tournent ensemble.

## 2026-12-28 — premier essai du test général du modèle sous Windows

- Deuxième passage complet (commit 27349547) : 163 tests réussis sur 164 ; reste le rappel des fiches sur 1 200 fiches.
- `tests/smoke-test.sh` lancé seul sous Windows : ses 28 étapes passent, puis la mise à jour depuis v0.11.0 échoue. Le chemin du modèle
  était écrit dans `.copier-answers.yml` sous la forme `/d/…`, que Copier ne lit pas. Corrigé dans le test.
- Même défaut dans `aic.sh repair-copier-metadata --src-path /c/…` : le chemin est converti avant d'être écrit. Cas ajouté à `test-windows-arguments.sh`.

## 2026-12-29 — traversée par les contrôles de livraison découpés en parts

- `_lib.sh` reçoit trois fonctions nouvelles (`_aic_jobs_to`, `_aic_parallel_lines`, `_aic_parallel_stop`) ; aucune fonction existante n'est modifiée. Preuves et mesures : `core/hooks-sans-sous-processus`, 2026-12-29.
