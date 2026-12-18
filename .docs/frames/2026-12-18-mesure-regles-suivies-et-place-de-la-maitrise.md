---
frame_id: "2026-12-18-mesure-regles-suivies-et-place-de-la-maitrise"
status: "draft"
scope_probable: "product ou quality (décision 2 en attente)"
route: "manual"
level: "high"
evidence: "Lectures du 2026-12-18 sur origin/main en v1.31.2 : PROJECT_STATE.md, CONTRIBUTING.md:55-80, .docs/features/product/agent-efficacy-benchmark.md, docs/benchmarks/reports/2026-11-23-retrait-mesh-rules.md, tests/bench/ (README.md, run-bench.sh:10, ablation.py, sources_usage.py), .docs/features/workflow/rangement-regles-metier-et-decisions.md:54,91-95, .docs/pilots/2026-10-17-reprise-excellence.md:42, .ai/config.yml:89 ; journal local d'une session du 2026-12-17 dans un dépôt de cadrage (poste du mainteneur, non versionné)."
next_hint: "EN PAUSE par décision du mainteneur (2026-12-18) : reprendre après la version qui livre feat/rangement-regles-metier-et-decisions. À la reprise : revérifier les faits de la section Analyse, trancher d'abord la question « où vit la maîtrise », puis soumettre les sept décisions une par une. Aucune fiche à créer avant accord explicite."
created_at: "2026-12-18"
updated_at: "2026-12-18"
---

# Frame 2026-12-18 — Mesurer si les règles sont suivies, et décider où vit la maîtrise

## Intention

Le mainteneur veut savoir si les règles du cadre sont réellement suivies par les agents. Point de départ : une analyse du 2026-12-18 qualifie ai_context ainsi : l'agent exécute et l'humain arbitre ; la manière de travailler avec un agent est inscrite dans des règles et des contrôles ; la compréhension de l'outil par ses utilisateurs n'est pas traitée. Limite relevée : la maîtrise est dans le système, pas chez ceux qui l'utilisent ; chaque trou se referme par une règle de plus, et rien n'en retire.

Piste de départ du mainteneur, à challenger : (1) des essais de comportement rejoués à chaque version ; (2) un budget de règles, pour pouvoir en retirer ; (3) plus tard, l'ouverture à d'autres utilisateurs. Écarté pour l'instant : ajouter de nouveaux contrôles.

Ce document est un cadrage en brouillon, mis en pause le jour même. Il ne crée aucune fiche et n'engage aucun lot.

## État

- 2026-12-18 : lecture de l'existant, relecture critique de cette lecture, puis discussion de fond sur la conception du produit.
- 2026-12-18 : le mainteneur met le chantier en pause jusqu'à la sortie de la version suivante. Aucune décision n'est prise.

## Analyse

### Ce qui existe déjà

- **Un banc d'essais d'agents** : `tests/bench/`, neuf exercices (demande, préparation, vérification), lanceur qui accepte n'importe quel agent (`tests/bench/run-bench.sh:10`). Aucune chaîne d'intégration continue ne le lance. Les 144 tests de `tests/unit` portent tous sur les scripts : aucun ne vérifie le comportement d'un agent.
- **Une fiche « preuve de valeur »** : `product/agent-efficacy-benchmark`, en relecture, trois blocages de protocole, échéance de décision produit du 2026-11-14 dépassée sans trace de décision.
- **Le retrait d'une règle avec témoin de même taille** : `tests/bench/ablation.py`. C'est déjà l'outil d'un « budget de règles ».
- **Des mesures sur sessions réelles** : `tests/bench/sources_usage.py` (ligne « Sources : »), `.docs/pilots/2026-12-02-longueur-reponses.md`.
- **Aucun plafond pour les textes** que les agents doivent lire. Le moratoire de `CONTRIBUTING.md:55-80` ne couvre que les scripts ; `.ai/config.yml:89` n'est qu'une alerte sur la taille d'une session.

### Ce que la campagne du 2026-11-23 permet de dire

- 144 essais, 24 par condition : seuls des écarts de réussite de 21 à 29 points étaient visibles (`docs/benchmarks/reports/2026-11-23-retrait-mesh-rules.md:33`). L'effet du retrait d'une seule règle sera bien plus petit : « rien ne s'est dégradé » ne voudra pas dire « la règle était inutile ».
- La campagne est « non probante » selon son propre rapport, et ses exercices donnaient à l'agent l'emplacement des faits. Elle a mesuré le coût des règles (environ 124 secondes par essai pour leur contenu), jamais leur utilité. Elle ne justifie donc aucun retrait.

### Le cas du 2026-12-17

- Un agent a cadré un ticket et créé trois fiches sans chercher les références des règles métier (`.docs/features/workflow/rangement-regles-metier-et-decisions.md:54`). La règle existait dans `.ai/workflows/business-knowledge.md` (1 156 lignes).
- Essai du relevé sur le journal de cette session : la fiche du ticket est écrite sans qu'aucune recherche de règles ait été lancée avant. Le relevé fonctionne donc pour cette question étroite.
- Piège constaté : la seule mention de la recherche dans le journal est le message de correction du mainteneur, le lendemain. Il faut compter les commandes lancées par l'agent avant la création, pas le texte.
- L'erreur a été rattrapée par le jugement du mainteneur, pas par la règle.
- Le contrôle prévu par le chantier de rangement vérifie qu'une fiche déclare ses règles, pas qu'une recherche a eu lieu (même fiche, lignes 91 à 95). Il complète un essai, il ne le remplace pas.

### Où vit la maîtrise : six façons de concevoir le produit

| Concept | Où vit la maîtrise | Après un incident | Faiblesse |
|---|---|---|---|
| Règles écrites et contrôles (état actuel) | Dans des textes que l'agent doit lire | On ajoute une règle | Le texte grossit, rien ne prouve qu'il est lu |
| Essais d'abord | Dans des demandes types avec leur résultat attendu | On ajoute un essai ; un texte ne reste que s'il fait réussir un essai | Coûteux à rejouer, ne teste que le prévu |
| Le chemin plutôt que la consigne | Dans les outils : impossible d'agir sans passer par la bonne étape | On modifie l'outil | Plus de code, rigide devant l'imprévu |
| Processus tenu par du code | Dans un enchaînement fixe d'étapes à consigne courte | On ajoute ou corrige une étape | Lourd pour les petites tâches |
| Exemples à imiter | Dans des fiches et des échanges modèles | On remplace l'exemple | Les défauts sont copiés, les exemples vieillissent |
| Compétence de l'utilisateur | Chez la personne qui pilote l'agent | On forme | Ne se diffuse pas par un dépôt |

ai_context est déjà un mélange : l'injection d'une fiche quand un fichier est touché relève du « chemin », le banc relève des « essais d'abord ». La question est le porteur principal.

**Avis de l'agent, non prouvé** : une obligation qui doit arriver à chaque fois va dans un outil ou une étape imposée ; le jugement reste chez l'humain et se montre par des exemples et des essais ; le texte se réduit à ce qui demande de juger. Tri proposé pour chaque règle existante : elle doit s'appliquer à chaque fois, elle devient un outil ou une étape ; elle demande de juger, elle devient un exemple ou un essai ; le modèle le fait déjà sans elle, elle est candidate au retrait.

Ce qui reste juste dans l'état actuel : la mémoire dans le dépôt (fiches, références, journaux), les mécanismes déjà en place, l'exigence de preuve, et la méthode par incidents, qui a fait l'inventaire des obligations. Ce qui est mal placé : des obligations confiées à du texte, et le réflexe « une règle de plus ».

## Incertitudes classées

- **Non prouvé** : qu'un mécanisme fasse mieux qu'un texte sur les règles du cadre. Vérification proposée sur un cas : transformer la règle « chercher la référence avant de créer une fiche » en étape imposée, puis regarder dans les sessions réelles si l'oubli disparaît.
- **Non prouvé** : la faisabilité d'un essai rejoué « cadre ce ticket ». Un cadrage est un dialogue ; le banc lance un agent seul, limité à 300 secondes par essai. Aucun coût de rejeu n'est annonçable avant un essai réel.
- **Limite connue** : le relevé sur sessions réelles ne lit que le poste du mainteneur et dit « fiche créée sans recherche », pas « le ticket contenait une règle métier ». Une tentative plus large de mesure par tâche s'est bloquée en octobre (`.docs/pilots/2026-10-17-reprise-excellence.md:42`).
- **Non retrouvé** : les 23 faux signalements du contrôle des secrets cités au départ.
- **Tension** : mettre des obligations dans des outils ajoute du code, ce que le moratoire sur les scripts limite.

## Non couverts

- Nouveaux contrôles.
- Preuve de valeur globale d'ai_context : elle reste à la fiche `product/agent-efficacy-benchmark`.
- Ouverture à d'autres utilisateurs. Un questionnaire aux développeurs est en brouillon depuis le 2026-10-17 (`.docs/pilots/2026-10-17-questionnaire-developpeurs.md`).
- Chantier `workflow/rangement-regles-metier-et-decisions` et reprise des fiches existantes.

## Décisions en attente

À soumettre une par une, après avoir tranché la question « où vit la maîtrise ».

1. Instrument principal : relevé sur sessions réelles d'abord (recommandé, limité à une règle et aux commandes réellement lancées), essais rejoués, ou les deux.
2. Où vit le chantier : dans la fiche du banc existante, ou dans une fiche distincte qui y renvoie. À lier au sort de l'échéance dépassée de cette fiche.
3. Règles mesurées au départ : la seule recherche de référence, ou deux ou trois.
4. Sort d'une règle non suivie : la réécrire, la déplacer ou la retirer, jamais en ajouter une.
5. Calendrier : mesurer avant la fusion du rangement, pour avoir une base de comparaison, ou après.
6. Agents couverts : Claude, Codex ou les deux.
7. Forme du budget de règles : plafond chiffré de texte, ou obligation pour toute règle ajoutée de citer la mesure qui la justifie.

## Plan

Aucun lot n'est engagé. À la reprise :

1. Revérifier les faits de la section Analyse sur la version alors publiée.
2. Trancher la question de fond, si possible par la vérification sur un cas décrite plus haut.
3. Soumettre les décisions, puis créer la fiche de cadrage après accord explicite du mainteneur.

Une mesure qui ne dépend pas du concept retenu juge le résultat (la fiche créée cite-t-elle la bonne référence ?) plutôt que le respect de la règle : elle reste valable si le porteur change.

## Critères d'acceptation (provisoires)

- Un taux, recalculable par une commande, sur les créations de fiches réelles, pour la première règle mesurée.
- Un essai n'est retenu que s'il échoue sans la règle et réussit avec, au moins deux fois sur trois.
- Un refus du fournisseur est compté comme essai invalide, pas comme échec.
- Au moins une décision de retrait, de déplacement ou de maintien d'une règle est prise sur la base de ces mesures.
