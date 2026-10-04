# Revue croisée Codex — v1.9.0, passe 2 — 2026-10-04 (gpt-6-astra, lecture seule)

VERDICT: blocked — une forme YAML valide masque encore un contrat et permet un niveau `standard` au lieu de `risky`.

Les six constats précédents, sur leurs cas précis :

1. **Fermé — commentaires YAML** : reconnus par les lecteurs de listes et de booléens (`.ai/scripts/_lib.sh:479`, `:679`).
2. **Fermé — maillage incomplet** : comparaison disque/index et contrôle du nombre de motifs compilés (`.ai/scripts/review-level.sh:304`).
3. **Fermé — métadonnées hors périmètre** : lecture des versions de base et du périmètre, puis union des signaux (`.ai/scripts/review-level.sh:343`, `:364`). Limite de couverture acceptée.
4. **Fermé — sources `.jinja`** : classement également sur le chemin rendu (`.ai/scripts/review-level.sh:207`).
5. **Fermé — seuil `08`** : rejet par l’expression numérique stricte (`.ai/scripts/review-level.sh:101`).
6. **Fermé — discussion contenant un secret en cas D** : scan avant copie et interdiction d’indexer pendant l’arrêt (`.ai/workflows/dev.md:222`, `:263`).

**Nouveau constat — Sévérité : élevée.**

- **Preuve** : avec `doc:` puis `  requires: {api_contract: true}`, `feature_doc_requires` retourne une valeur vide et le code 0. Reproduction exécutée sans écriture ; la forme en bloc retourne bien `true`. Le lecteur exige `requires:` seul sur sa ligne ([`_lib.sh:681`](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/_lib.sh:681)), puis le calcul assimile le résultat vide à une absence de signal ([`review-level.sh:275`](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/review-level.sh:275)).
- **Impact** : si la fiche couvrante utilise cette forme dans la base et le périmètre, un changement de code sans autre signal reste `standard`. Une preuve `adverse-review`, insuffisante pour ce contrat, devient admissible.
- **Correction attendue** : lire cette forme YAML ou la refuser explicitement avec `REVIEW_LEVEL: error`.
- **Validation** : ajouter un cas complet avec cette fiche couvrant `src/app.sh` ; exiger `risky` ou `error`, puis vérifier le refus d’une preuve `standard`.

L’adaptation de `test-adverse-review.sh` conserve toutes les assertions existantes, vérifié par comparaison avec HEAD. Le maillage vide concerne le dépôt temporaire.

Aucune écriture effectuée. Les suites unitaires n’ont pas été exécutées : les permissions interdisent aussi la création de fichiers temporaires.