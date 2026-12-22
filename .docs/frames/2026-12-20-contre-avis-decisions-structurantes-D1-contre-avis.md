---
decision: sha256:570b674b9397b3bc9ef1b5e04c3c7b431f94d40df0a224627c55010209540e48
decision_ref: .docs/frames/2026-12-20-contre-avis-decisions-structurantes.md#D1
reviewer: codex
verdict: défavorable
source: adverse-review
mode: decision
crossed: yes
model: gpt-5.6-sol
effort: high
duration_s: 63
previous_opinion: défavorable sha256:570b674b9397b3bc9ef1b5e04c3c7b431f94d40df0a224627c55010209540e48
---
## Objection

Contexte chargé : cadrage D1, fiche du lot 1, journal associé et moratoire Bash ; aucun sous-agent.

L’option décisive manque : conserver le lot 1 déjà construit, puis l’essayer sur de vraies décisions encore ouvertes avant les lots 2 et 3. Le cadrage affirme lui-même que l’effet sur les décisions reste inconnu et le classe comme bloquant pour les lots 1 à 4, tout en recommandant néanmoins les lots 1 à 3 (`.docs/frames/2026-12-20-contre-avis-decisions-structurantes.md:175-181`, `:194-207`).

Hypothèse — les 432 secondes et l’apport nouveau des cinq avis ne sont étayés par aucune trace distincte trouvée dans le dépôt. Surtout, le protocole exigeait que le mainteneur classe chaque avis « utile » ou « inutile » ; D1 ne rapporte pas ce résultat (`.docs/frames/2026-12-20-contre-avis-decisions-structurantes.md:158-160`).

## Coût si la décision est fausse

A ajoute un contrôle et une procédure de pilotage avant d’avoir prouvé leur utilité sur une décision réelle ouverte (`.docs/frames/2026-12-20-contre-avis-decisions-structurantes.md:161-164`). Le risque est un rituel durable : davantage de code distribué, de documentation et de maintenance. Ce coût compte particulièrement puisque Bash est déjà présenté comme le principal coût de maintenance et que sa croissance est gelée par défaut (`CONTRIBUTING.md:55-67`).

La règle d’arrêt après dix décisions limite la durée de l’erreur, mais elle ne supprime ni le coût de construction des lots 2 et 3 ni leur éventuel retrait (`.docs/frames/2026-12-20-contre-avis-decisions-structurantes.md:131-142`).

## Meilleur argument contre la recommandation

Le lot 1 suffit désormais pour mener l’expérience utile : la commande existe et un appel réel a réussi, mais il concernait précisément une décision déjà prise (`.docs/features/core/aic-review-adverse-ai.worklog.md:237-248`). Il faut donc s’arrêter provisoirement là, observer quelques décisions prospectives, puis automatiser seulement si un contre-avis modifie réellement un choix, une option ou une condition.

Sources : fichiers cités ci-dessus ; recherche ciblée dans `.docs`, `.ai` et `CONTRIBUTING.md`. Lecture terminée, sans écriture ni test.

VERDICT: défavorable