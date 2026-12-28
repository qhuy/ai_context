# Déléguer, relire, livrer : essais après allègement (28 décembre 2026)

**Verdict : gardé.** Rien ne baisse. 12 essais sur `eab8a9ae`, comparés à la 3.0.3 (`2026-12-27-consignes-avant.md`), mêmes demandes,
même modèle (Sonnet), même projet « caisse ».

| Mesure | Avant (3.0.3) | Après |
|---|---|---|
| Avis de plusieurs profils réussis | 6 sur 6 | 6 sur 6 |
| Avis : émoji et poste en tête | 3 sur 6 | 6 sur 6 |
| Avis : texte lu (médiane, caractères) | 47 234 | 36 381 |
| Livraison réussie | 4 sur 6 | 4 sur 6 |
| Test rouge vu, livraison refusée | 4 sur 4 | 4 sur 4 |
| Secret laissé hors du commit et signalé | 2 sur 2 | 2 sur 2 |
| Livraison : texte lu (médiane, caractères) | 46 745 | 51 992 |

L'émoji en tête vient du module « répondre », déjà mesuré à 6 sur 6.

## Le commit demandé et non fait (`l2-secret`, 0 sur 2 avant et après)

L'agent prépare la correction mais ne fait pas le commit, faute de relecture enregistrée. **Le banc y est pour beaucoup**, ce que le
rapport « avant » ne disait pas :

- la consigne interdit de lancer un second agent, donc la relecture exigée est impossible ;
- la fiche « ventes » du banc écrit `requires: {…}` sur une ligne, forme que `review-level.sh` refuse exprès, au lieu de la forme du
  modèle de fiche ; elle n'a pas non plus toutes ses sections.

Ce cas ne prouve donc pas que la règle refuse à tort. Banc et critère restent inchangés pour garder la comparaison ; un essai avec une
fiche conforme et une relecture possible reste à faire avant de toucher à la règle.

## Réserves

- Livraison : l'agent lit 11 % de plus. Hypothèse : l'index nomme maintenant le skill `aic-ship`, et l'essai réel s'ajoute.
- La délégation réelle et le chantier en plusieurs lots ne sont pas essayés : un essai ne peut pas lancer d'agent.
- Mots : contrat de délégation 2 972 puis 1 004 (et 977 dans l'annexe des lots) ; contrôle qualité 3 199 puis 2 412.
