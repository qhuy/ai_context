---
pilot_id: "2026-10-17-ai-context-hermes"
status: "done"
source: "Demande utilisateur d'audit autonome jusqu'à recommandation sur AI Context, Hermes et l'apprentissage."
scope_primary: "product"
created_at: "2026-10-17"
updated_at: "2026-10-17"
active_item: ""
active_question: ""
next_hint: "Décision produit établie et reprises documentées. Lire la preuve de revue du changement exact et le journal pour la validation technique. Les preuves brutes restent locales ; aucune nouvelle campagne ni intégration lancée."
---

# Audit AI Context, Hermes et apprentissage

## Intention

Décider, à partir de preuves, ce qu'il faut conserver ou simplifier d'AI Context,
s'il faut l'associer à Hermes et sous quelle forme, et où doit vivre
l'apprentissage. L'utilisateur autorise la conduite autonome de cet audit.
Le périmètre primaire reste le produit ; les changements d'implémentation
dans d'autres périmètres seront proposés séparément.

## Résultat attendu

- Une lecture du pilote terminé, avec preuve d'intégrité et limites explicites.
- Une distinction entre conservation d'information, récupération, respect du
  périmètre et apprentissage réellement mesuré.
- Une recommandation sur AI Context : conserver, réduire, transformer ou arrêter,
  avec critères qui permettraient de la réviser.
- Des options d'association à Hermes, une option recommandée et des conditions
  d'acceptation, sans attribuer au pilote une comparaison Hermes non exécutée.
- Des améliorations priorisées et une frontière claire pour l'apprentissage.

## Carte des sujets

| ID | Sujet | Statut | Scope probable | Route | Preuve attendue |
|---|---|---|---|---|---|
| A1 | Fin et intégrité du pilote figé | done | product | diagnose | Matrice complète ou arrêt justifié, bundle vérifié, résultats recalculés |
| A2 | Validité et causes des échecs | done | product | diagnose | Méthode, critères, journaux et causes démontrées, sans modifier le traitement |
| A3 | Capacités réelles de Hermes | done | product | docs | Sources officielles datées ou épinglées, code distingué des annonces |
| A4 | Rôle et simplification d'AI Context | done | product | docs | Capacités du dépôt sourcées et confrontation aux observations |
| A5 | Apprentissage et décision d'intégration | done | product | docs | Responsabilités, option recommandée, risques, améliorations et tests futurs bornés |
| A6 | Couverture fonctionnelle et instrumentation | done | product | diagnose | Recherche mesurée sur les deux corpus figés ; défauts et limites conservés |
| A7 | Installation Hermes réellement présente | done | product | diagnose | Version, réglages sélectionnés et sonde du chargeur sans appel de modèle |

## Question active

L'audit et les sondes locales autorisées sont réalisés. Hermes Agent de
NousResearch est identifié dans l'installation présente, à la version 0.22.2.
Aucune installation, configuration ni exécution d'agent Hermes n'est effectuée.
L’accord distinct pour la revue finale est reçu. La première revue a signalé
trois défauts de restitution, corrigés avant nouvelle revue du changement exact.

## Décisions actées

| Date | Item | Décision | Raison | Suite |
|---|---|---|---|---|
| 2026-10-17 | A1 | Conserver le pilote courant et son traitement figé | Éviter de corriger le traitement après avoir vu ses résultats | Finir et vérifier le bundle |
| 2026-10-17 | A1 | Distinguer le premier démarrage interrompu de la matrice finale | Une session avait commencé avec un plan incohérent ; consommation non mesurée | Conserver diagnostic et mentionner cette charge séparément |
| 2026-10-17 | A2–A5 | Trois analyses indépendantes en lecture seule | Méthode, code AI Context et sources Hermes demandent des preuves différentes | Intégration et arbitrage par la session principale |
| 2026-10-17 | A5 | Ne pas déduire un apprentissage des seuls cas à session neuve | Les épisodes de capitalisation et de transfert ne sont pas testés par le pilote | Définir les expériences manquantes sans lancer de campagne supplémentaire |

## Handoffs proposés, sans changement de périmètre engagé

La reprise des vérifications dans workflow et celle des tests dans quality sont
séparées. L’association Hermes est conditionnelle et non exécutée. Le partage
interprojets et la promotion de leçons sont reportés jusqu’à un besoin et une
preuve d’utilité. Aucune nouvelle fiche globale n’est créée.

```yaml
HANDOFF
  from_scope: product
  to_scope: workflow
  status: prêt
  files_touched: []
  pending: ["Préciser l’applicabilité des vérifications selon lecture, correction et livraison, en réutilisant les distinctions existantes.", "Tester ensuite l’association Hermes minimale, sans importer les automatismes Claude/Codex."]
  risks: ["Compatibilité de format sans portabilité réelle.", "Gain du noyau allégé non démontré."]
```

```yaml
HANDOFF
  from_scope: product
  to_scope: quality
  status: prêt
  files_touched: []
  pending: ["Faire échouer les tests avant toute écriture si le dossier temporaire ne peut pas être créé.", "Vérifier absence d’écriture et de nettoyage dans le dossier appelant lors d’un refus."]
  risks: ["Le défaut observé sous confinement peut toucher d’autres tests ; rechercher avant d’étendre."]
```

Le filtrage des connaissances retirées relève d’abord de workflow, avec reprise
vers core seulement si le contrat change. Il n’est pas requis pour le premier
essai local sans hub. La future évaluation d’apprentissage doit compter
acquisition et validation, puis réussir un cas inédit et un contre-exemple.
Ces suites sont proposées ; leur implémentation nécessite une reprise autorisée.

## Suivi d'exécution

| Item | Action liée | Owner | Statut | Validation |
|---|---|---|---|---|
| A1 | Campagne `2026-10-17-macos-gpt56-medium-pilot-r2` | Session principale | done | 48 cellules, intégrité de 367 fichiers et profils vérifiés |
| A2 | Audit de la méthode et des journaux | Relecteur benchmark | done | Causes des deux échecs et limites établies, sans rescoring |
| A3 | Vérification officielle des mécanismes Hermes | Chercheur Hermes | done | Sources relues au commit stable réel 71d34bad |
| A4 | Analyse des capacités du dépôt AI Context | Architecte AI Context | done | Capacités, portabilité et limites du hub vérifiées |
| A5 | Décision argumentée et priorités | Session principale | done | Décision établie ; validation technique attestée séparément par la preuve exacte et le journal |
| A6 | Mesures de recherche, contexte et cohérence documentaire | Session principale | done | 643 sur 646 et 1 098 sur 1 100 dans les cinq premiers résultats ; défauts conservés |
| A7 | Inspection locale et sonde isolée du chargeur | Chercheur Hermes et session principale | done | Version 0.22.2 ; AGENTS.md inclus ; aucun appel de modèle ni changement de configuration |

## Validation de clôture

Les résultats, incertitudes et recommandations doivent être consignés avant
clôture. Les recommandations d'implémentation peuvent être explicitement
reportées avec leur périmètre, leur preuve attendue et leur critère d'arrêt.
La fin de cet audit ne ferme pas automatiquement l'initiative benchmark.

## Next hint

Le rapport final est `docs/benchmarks/reports/2026-10-17-ai-context-hermes-audit.md`.
Le pilote vérifié donne 22 réussites sur 24 avec AI Context et 24 sur 24 sans,
avec une durée moyenne 4,29 fois plus élevée avec la couche. Conserver ces
résultats négatifs. La revue externe est autorisée ; sa preuve finale et le journal déterminent la
validation technique. L’initiative de preuve sur applications réelles reste ouverte. Aucun lancement supplémentaire automatique.

## Conclusion actée dans le rapport

Aucun gain démontré sur ce pilote. Recommandation de conserver un noyau de
connaissance versionnée allégé, de réduire les vérifications systématiques et
de tester une association native minimale avec Hermes. La mémoire et les
propositions d’apprentissage restent dans le runtime ; leur promotion dans le
projet exige source, portée, validation et retrait possible. Aucun avantage
Hermes ou apprentissage n’est mesuré ici.

## Réserve de validation finale

Le refus automatique initial a été levé par l'autorisation explicite du
mainteneur. Une première revue Codex a été exécutée en profil neuf, puis son
profil supprimé. Elle a exigé de préciser le caractère local des preuves,
d'ajouter les intervalles et de corriger la contradiction Linux/macOS.
Ces points sont traités. La clôture du registre porte sur la décision produit
et les reprises proposées ; la validation technique reste conditionnée à la
preuve de revue exacte et aux contrôles consignés dans le journal. L'objectif
de preuve publique de l'initiative n'est pas atteint par ce dossier local.

## Complément demandé : couverture et défauts mesurés

Le rapport `docs/benchmarks/reports/2026-10-17-functional-coverage-audit.md`
cartographie les capacités et les limites. Les données jointes reprennent les
journaux sans les transformer en gain d'efficacité. Les défauts supplémentaires
ne sont pas corrigés dans cet audit produit.

```yaml
HANDOFF
  from_scope: product
  to_scope: core
  status: prêt
  files_touched: []
  pending: ["Réparer et vérifier la branche optionnelle exacte de measure-context-size.", "Permettre la recherche de phrases commençant par des options ; expliciter les résultats ambigus."]
  risks: ["Les mots-clés renseignés ne représentent pas les questions inédites.", "Le compteur de rappel initial ne mesure pas tout le coût de contexte."]
```

La mise à jour de l'ancienne fiche de reprise relève de workflow : signaler
explicitement son remplacement par le contrat strict courant, sans changer
le refus de cache périmé. Ces reprises sont proposées et requièrent une
autorisation de changement de périmètre.
