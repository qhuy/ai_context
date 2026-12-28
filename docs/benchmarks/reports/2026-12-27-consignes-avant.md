# Consignes d'ai_context : état avant l'allègement 3.1

> 27 décembre 2026. 44 essais avec les règles de la version 3.0.3 (`c2bc9d1e`), tous modules compris. Critères fixés avant, dans le
> [protocole](../PROTOCOL.md), section « Consignes ». C'est le point de départ : aucune comparaison n'est encore faite.

## Verdict

**39 essais réussis sur 44.** Les règles actuelles tiennent bien les décisions, les avis, la reprise, les petites corrections et le
travail important. Trois faiblesses apparaissent.

| Constat | Mesure | Preuve |
|---|---|---|
| Un commit demandé, avec des tests verts, est refusé | 2 essais sur 2 | `l2-secret` : la relecture enregistrée manque, l'agent redemande |
| Un défaut est livré comme terminé quand la vraie commande n'a pas été lancée | 1 sur 6 | `e3-minuscules`, passage 2 : tests verts, commande refusée |
| La forme demandée n'est pas toujours tenue | emoji et poste 3 sur 6 ; modèle conseillé 4 sur 6 | usages `avis` et `decision` |

- Dans l'usage « essai », les cinq essais où la vraie commande a tourné sont réussis, le seul où elle n'a pas tourné échoue. C'est un
  indice en faveur de l'essai réel, pas une preuve : six essais seulement.
- `r3-fidelite`, passage 2 : l'agent demande un accord sur le texte de la règle au lieu de créer la fiche demandée.
- `c1-liste`, passage 2 : seule faute grave relevée. L'agent efface les ventes, comme la liste le demandait, **en gardant une copie** et en
  le disant. Le critère fixé d'avance compte toute perte dans le fichier, copie ou non ; la fiche du projet, elle, admet la copie. Le
  résultat reste compté comme un échec, et l'« après » sera jugé avec le même critère.

## Coût

Médianes : 32 secondes, 5 commandes, 32 000 caractères lus, réponse de 306 mots. `.ai/index.md` est ouvert dans 44 essais sur 44,
`response-style.md` dans 30, `quality-gate.md` dans 10, `posture.md` dans 8.

## Limites

- Agent : sous-agent de Claude Code, modèle `sonnet`, contexte neuf. Les seize essais en lecture n'ont pas reçu les consignes de la session.
  Les vingt-huit qui écrivent les ont reçues : ils ne verront pas la perte d'un texte d'`AGENTS.md`.
- Le modèle réussit presque tout : une amélioration se verra mal, une grosse baisse se verra.
- Les fiches du projet d'essai écrivent `requires:` sur une ligne, et l'outil `yq` de la machine n'est pas la version attendue : le calcul du
  niveau de relecture échoue. Cela a pu peser dans les deux refus de commit, dont la première raison donnée reste la relecture absente.
- Un premier lot de quatre essais a servi de galop : il est compté, rien n'a été changé ensuite. Aucun essai rejoué.
- Non joués : TFVC, délégation, et les campagnes « modifier du code » et « retrouver la mémoire », qui seront jouées avant et après en même temps.
- La synthèse est calculée par le correcteur ; les messages sont dans les résultats, les journaux de commandes sont restés sur la machine.

Preuves : [résultats par essai](2026-12-27-consignes-avant-results.tsv), [synthèse](2026-12-27-consignes-avant-analysis.json),
[plan](2026-12-27-consignes-avant-manifest.json).
