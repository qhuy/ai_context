---
decision: sha256:db3b17e7ad6bb65444cbe9614fb0bfd60f9600d1306ca704553264161e342b4c
decision_ref: .docs/frames/2026-12-20-barriere-obligatoire-au-commit.md#D3
reviewer: codex
verdict: favorable avec réserves
source: adverse-review
mode: decision
crossed: yes
model: gpt-5.6-sol
effort: high
duration_s: 60
---
## Objection

B réunit deux décisions différentes. Signaler par défaut est prudent, mais promettre ensuite le refus par défaut après seulement deux essais ne l’est pas. Le protocole fixe 50 commits et 20 envois uniquement pour ce dépôt ; pour les deux projets externes, il fixe une durée, mais aucun volume minimal ni critère d’acceptation (`.docs/frames/2026-12-20-barriere-obligatoire-au-commit.md:299-314`).

Une option manque : adapter le défaut au mode d’adoption. Le mode « strict » annonce déjà des contrôles renforcés et une intégration continue potentiellement rouge, tandis que « standard » est le défaut et « lite » exclut les hooks (`copier.yml:238-245`). La politique pourrait donc être : refus en mode strict, signalement en standard, absence de hook en lite ou hors Git. Cela respecte mieux le choix déjà demandé au projet.

Enfin, l’indisponibilité de l’intégration continue est généralisée à tort. Le dépôt prouve seulement qu’un workflow précis, sur une branche précise, n’a pas démarré à cause de la facturation (`.docs/features/core/tech-stack-presets.md:56-61`). Il ne prouve pas qu’aucun des projets pilotes ne peut fournir une preuve en intégration continue.

## Coût si la décision est fausse

Un refus généralisé peut interrompre les commits après une mise à jour majeure, alors que les hooks doivent encore être activés dans chaque copie locale (`template/README_AI_CONTEXT.md.jinja:10-16`). Les projets sans commande de suite obtiennent en outre un résultat « non vérifié », jamais vert (`.docs/features/quality/review-evidence-gate.md:132-136`). Le coût serait donc supporté précisément par les projets les moins préparés, sans preuve suffisante que le bénéfice compense cette interruption.

## Meilleur argument contre la recommandation

B tient pour la première étape : signaler par défaut dans une version mineure est réversible et produit les données manquantes. Elle ne tient pas pour la promotion automatique au refus après « deux projets ». La solution moins chère est de conserver le signalement en mode standard et de faire du mode strict le terrain du refus par défaut, avec un seuil mesurable de commits, d’envois et de faux refus.

Sources : `.ai/index.md` ; fichiers et lignes cités ci-dessus. Lecture terminée, sans test ni modification.

VERDICT: favorable avec réserves