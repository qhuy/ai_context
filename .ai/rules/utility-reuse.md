# Réutilisation des capacités techniques

Contrat commun Claude / Codex, chargé avant de créer ou étendre un utilitaire,
helper, adapter technique, extension, hook partagé ou une fonction générique,
y compris si elle est privée ou intégrée à un composant métier.

## Avant toute écriture

1. Décrire la capacité par son usage (export CSV, téléchargement, dates...),
   son environnement et ses contraintes. Lire les emplacements locaux dans
   `.ai/project/utility-roots.json` ; s'ils manquent, les établir à partir du code
   et des dépendances avant de créer un utilitaire. Ne pas inventer un dossier
   `utils` dans la feature pour débloquer le travail.
2. Rechercher dans le Feature Mesh avec `features-search.sh` par intention,
   environnement et synonymes, sans filtre excluant les fiches `done`.
   Consulter les candidats et leur implémentation. Compléter par `docs-search.sh`
   puis une recherche de code ciblée dans les racines communes et les appels
   techniques concernés, même dans d'autres features. Un échec d'outil ou une
   recherche tronquée n'est jamais une preuve d'absence.
3. Consigner dans la fiche du travail, section Décisions : requêtes/périmètre,
   candidats examinés (chemins), choix **réutiliser / étendre / créer** et motif.
   Si créer : expliquer pourquoi chaque candidat proche ne convient pas,
   nommer la racine canonique et la fiche de capacité. Si réutiliser : indiquer
   le point d'entrée et ajouter `depends_on` vers la fiche de capacité.
4. Réutiliser en priorité ; étendre le contrat commun si cela reste compatible.
   Une extraction nécessaire dans un autre scope donne lieu à un HANDOFF ; elle
   ne justifie pas une copie locale provisoire. Le scope d'édition ne limite
   jamais le périmètre de recherche en lecture seule.

## Emplacement et frontières

Un environnement = un ensemble pouvant partager une dépendance sans cycle ni
incompatibilité d'exécution. Il possède UNE racine canonique. Exemples : une
famille de projets `Common.*` sous `Common Libraries` pour .NET ; `lib` pour
un frontend navigateur ; un package partagé dans un monorepo. Ces noms ne sont
pas imposés par le template. Ne pas créer un environnement par feature pour
contourner la règle. Plusieurs runtimes réellement incompatibles peuvent avoir
des racines distinctes, avec justification dans le contexte projet.

Toute nouvelle mécanique générique vit sous cette racine, organisée par
capacité, sans dépendre des features consommatrices. Les colonnes métier,
autorisations, filtres et calculs de domaine restent dans leur module.
Les utilitaires historiques dispersés sont documentés comme dette dans la
fiche pertinente ; ne pas les déclarer canoniques, ne pas les recopier et ne pas
les déplacer en masse sans chantier dédié. Une capacité existante insuffisante
doit exposer ses limites ; la règle ne force pas l'utilisation d'un code erroné.

## Registre : le Feature Mesh uniquement

Créer ou compléter une fiche `type: contract` par capacité cohérente :

```yaml
type: contract
capabilities: [dotnet/xlsx-export]
keywords: [export Excel, classeur, xlsx]
touches: [Common Libraries/Common.ExcelGenerator/ExcelGenerator.cs]
```

`capabilities` contient des clés `environnement/nom` en kebab-case, indexées et
recherchables. Une clé possède un seul fournisseur non archivé/non déprécié.
Les `touches` nomment les fichiers d'implémentation précis sous la racine ; les
tests, miroirs du template et consommateurs se relient via `touches_shared`
ou `depends_on`. Le corps de la fiche donne point d'entrée, exemples, types,
limites, erreurs, dépendances autorisées et validation. Une fiche `draft` peut
décrire une extraction future sans `capabilities` avant que ses fichiers existent.
Les fiches obsolètes restent consultables mais ne sont pas des fournisseurs actifs.

Exception, outil de maintenance propre au dépôt : un outil qui n'est ni distribué
(exclu du modèle ou du produit livré) ni appelé par un autre composant, par
exemple l'outillage source-only d'un modèle Copier, n'exige pas de fiche
`type: contract`. La décision consignée dans la fiche qui le porte suffit
(requêtes, candidats, choix, racine) et vaut fiche de capacité. Dès qu'un second
usage apparaît ou que l'outil est distribué, la fiche de capacité redevient
obligatoire.

La configuration suivante ne contient AUCUN catalogue de capacités : seulement
les racines propres au projet, dans `.ai/project/utility-roots.json`, conservées
par Copier (`_skip_if_exists` sur `.ai/project/**`). Le template ne la livre pas :
un projet qui vient d'adopter la règle n'a pas ce fichier, le contrôle est alors
un no-op et rien ne casse. Le créer est le premier geste d'adoption, au moment où
la première capacité est déclarée. Format JSON et non YAML parce que le contrôle
le lit sous `require_cmd jq` : un fichier illisible fait échouer la gate au lieu
de la rendre muette. Exemple :

```json
{"version":1,"roots":[
  {"environment":"dotnet","root":"Common Libraries"},
  {"environment":"bob-browser","root":"Apps/bob-frontend.dtc-apps.com/lib"}
]}
```

## Contrôles et revue

`check-features.sh --no-write` appelle `check-utility-capabilities.sh` : forme des
métadonnées, fournisseur unique, environnement déclaré, racine unique, fichiers
existants et emplacement canonique. La CI et la quality gate sont communes à
Claude et Codex ; aucun hook propre à un agent n'est nécessaire pour cette garantie.
L'absence de configuration et de capacités préserve les projets historiques,
mais ne dispense pas un agent de la procédure avant une nouvelle création.

Avant livraison, examiner le delta, y compris les fonctions locales : la trace
de recherche existe-t-elle, une abstraction a-t-elle été recopiée, le placement
et les dépendances sont-ils corrects ? Un nouveau générique hors racine ou une
création sans recherche documentée est un NO-GO de revue. Les checks structurels
ne détectent pas une copie non déclarée ni toutes les équivalences sémantiques.
Après adoption d'une capacité, ajouter si utile un guard natif du projet pour
interdire les appels directs au moteur hors du module canonique ; conserver
les exceptions historiques explicitement bornées, jamais une nouvelle allowlist
silencieuse pour faire passer une feature.
