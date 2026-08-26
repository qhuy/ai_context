---
pilot_id: "2026-08-26-recherche-intentionnelle-limites"
status: "done"
source: "demande utilisateur du 2026-08-26"
scope_primary: "core"
created_at: "2026-08-26"
updated_at: "2026-08-26"
active_item: ""
active_question: ""
next_hint: "tag local v1.1.3 autorisé ; aucun push ni update consommateur sans confirmation séparée"
---

# Pilot 2026-08-26 — Limites de la recherche intentionnelle

## Intention

Corriger les limites restantes de la recherche intentionnelle v1.1.2 dans
`ai_context`, puis préparer la release autorisée sans modifier les dépôts
consommateurs.

## Résultat attendu

- Les intentions titre/id + un keyword sont retrouvées sans fusion de keywords.
- Les résultats multi-termes insuffisamment couverts sont filtrés et expliqués.
- Le reminder global représente plusieurs scopes sous sa limite de 20 fiches.
- Un changement non canonique ne déclenche qu'une comparaison de manifeste.
- Les tests, mesures, docs et le verdict de release sont traçables.

## Carte des sujets

| ID | Sujet | Statut | Scope probable | Route | Preuve attendue |
|---|---|---|---|---|---|
| P1 | Score composé titre/id + keyword isolé | done | core | fix | TVA et Countries top 1 ; exacts inchangés ; aucun cumul inter-keywords |
| P2 | Seuil de couverture multi-termes | done | core | fix | requête à 1/4 vide ; requêtes 1 terme et `problème ui` préservées |
| P3 | Reminder équilibré sous limite globale | done | core | fix | fixture 32/57/4/7 représentée en 20 ids et taille compacte |
| P4 | Checkpoint de fraîcheur après worklog | done | core | fix | un seul scan, puis ajout/suppression/renommage/fail-closed verts |
| P5 | Documentation, benchmark et verdict | done | core | docs | gate propre, 61/61 unitaires, smoke PASS, verdict GO |

## Question active

Aucune. Contexte de clôture :

- Les quatre diagnostics sont prouvés sur v1.1.2 et leurs correctifs passent le gate complet.
- Le benchmark conserve 922/922 occurrences dans le top 5 et toutes les formulations uniques au
  rang 1 ; les six formulations dupliquées restent explicitement ambiguës.
- L'interdiction initiale de tag a été levée par le « go, et création nouveau tag » du
  2026-08-26 : le commit fonctionnel `c8f8e2a` et le tag local `v1.1.3` sont autorisés.
- Le push et les updates de `BOB.Cadrage` / `BOBV2` restent soumis à une confirmation séparée ;
  `ticketing.apps` demeure strictement hors mutation.

## Décisions actées

| Date | Item | Décision | Raison | Suite |
|---|---|---|---|---|
| 2026-08-26 | P1-P4 | Un scope primaire `core/feature-intent-retrieval` | Les quatre défauts touchent le même contrat de recherche et ses caches | Tests rouges puis corrections runtime/template |
| 2026-08-26 | P5 | Aucun tag ni `copier update` | Contrainte utilisateur explicite | Rendre seulement un verdict de release |
| 2026-08-26 | P5 | Commit et tag local `v1.1.3` autorisés | Nouvelle confirmation utilisateur, postérieure au verdict | Finaliser les métadonnées et le gate ; ne pas pousser ni updater les consommateurs |

## Handoffs

```text
HANDOFF
  from_scope: core
  to_scope: workflow
  status: accepté par la demande pour le reminder partagé
  files_touched: [.ai/scripts/pre-turn-reminder.sh, template/.ai/scripts/pre-turn-reminder.sh.jinja]
  pending: []
  risks: [aucun changement de scope primaire]
```

## Suivi d'exécution

| Item | Action liée | Owner | Statut | Validation |
|---|---|---|---|---|
| P1 | Scoring candidats composés | Codex | done | test qualité ciblé + benchmark 922 keywords |
| P2 | Couverture explicable | Codex | done | JSON + contre-exemple 1/4 |
| P3 | Round-robin scopes | Codex | done | test reminder compact 32/57/4/7 |
| P4 | Checkpoint témoin | Codex | done | test fraîcheur + microbenchmark 3×50 appels |
| P5 | Docs/gate/verdict | Codex | done | gate structurelle ; 61/61 unitaires ; smoke PASS ; reviews sans constat |
| P5 | Release locale v1.1.3 | Codex | done | commit fonctionnel séparé, gate release complet, tag sur le commit de release |

## Validation de clôture

- Tous les items sont `done`, `dropped`, `handoff` ou explicitement reportés.
- La fiche `core/feature-intent-retrieval` porte les décisions et preuves fraîches.
- Les checks ciblés, benchmark et quality gate sont renseignés.

## Next hint

Le tag local `v1.1.3` est autorisé sur le commit de release. Ne pousser ni `main` ni le tag, et ne
lancer aucun `copier update` dans `BOB.Cadrage` ou `BOBV2`, sans confirmation séparée.
