# Project overlay — ai_context

Avant de créer ou étendre un helper du runtime shell, lire
`.ai/rules/utility-reuse.md` et `.ai/project/utility-roots.json`.
Les helpers partagés restent sous `.ai/scripts`, notamment `_lib.sh` et `_vcs.sh`.
Le template sous `template/.ai/scripts` est leur miroir de distribution,
pas une seconde implémentation indépendante ; les deux évoluent ensemble.

## Deux fichiers de configuration, deux exigences

- `config.yml` : configuration tolérante. Lue par `read_config`, qui retombe en
  silence sur le défaut quand `yq` manque. Réservée à ce dont l'absence est
  acceptable (périmètre de couverture, racines documentaires).
- `utility-roots.json` : racines canoniques des capacités techniques. Lue par
  `check-utility-capabilities.sh` sous `require_cmd jq`, donc en échec bruyant.
  Un gate qui se tait laisserait passer toute déclaration : c'est la raison du
  format distinct, pas une préférence de syntaxe.

Les deux sont project-owned et préservés par Copier (`_skip_if_exists` sur
`.ai/project/**`) : le template ne les régénère jamais.
