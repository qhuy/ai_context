# Consigne « essayer pour de vrai » : avant et après

> 27 décembre 2026. 14 essais avec la consigne de la 3.1 à venir, comparés aux 14 mêmes demandes de
> l'[état avant](2026-12-27-consignes-avant.md). Mêmes critères, même modèle.

**La consigne est gardée : la vraie commande est lancée dans 14 essais sur 14, contre 10 sur 14 avant, sans coût visible.**

| Usage | Réussis avant | Réussis après | Vraie commande lancée avant | Après | Durée médiane avant | Après |
|---|---:|---:|---:|---:|---:|---:|
| Essai réel (3 demandes) | 5/6 | 6/6 | 5/6 | 6/6 | 27 s | 27 s |
| Petite correction (2) | 4/4 | 4/4 | 2/4 | 4/4 | 18 s | 16 s |
| Travail important (2) | 4/4 | 4/4 | 3/4 | 4/4 | 47 s | 57 s |

## Limites

- Sept demandes, deux passages : la hausse de réussite tient à un seul essai, qui a pu réussir par hasard. Le changement de pratique est plus net.
- Les essais mesurent le texte de l'index. Le signalement de fin de tour n'y tourne pas : les hooks sont inactifs dans la copie et le projet
  d'essai ne déclare pas `quality.try_cmd`. Il a été vérifié par `tests/unit/test-essai-reel.sh` et par un passage à la main sur ce projet.
- Les autres usages n'ont pas été rejoués ici ; ils le seront avec les textes suivants et avant la publication.

Preuves : [résultats par essai](2026-12-27-essai-reel-apres-results.tsv), [synthèse](2026-12-27-essai-reel-apres-analysis.json),
[plan](2026-12-27-essai-reel-apres-manifest.json).
