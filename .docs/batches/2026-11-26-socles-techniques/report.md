# Chantier « socles-techniques » — terminé le 26/11/2026 à 11 h 57

**PR de suivi** : https://github.com/qhuy/ai_context/pull/23. Elle se fusionne en dernier (action 17).

11 lots prévus : 2 livrés avec des décisions à valider · 9 non livrés, à reprendre.

Ce compte rendu est assemblé à partir des fichiers de lot du dossier `.docs/batches/2026-11-26-socles-techniques`, sur la branche de suivi `aic/batch-2026-11-26-socles-techniques`. Le détail de chaque lot, dont ses rondes de correction, est dans son fichier. Les mots propres au chantier sont expliqués à la fin, section « Mots utilisés ».

## Ce que vous avez à faire, dans cet ordre

Les commandes se tapent dans un terminal ouvert à la racine du dépôt. Sur le poste MacBook-Pro-de-Huy.local, c'est ce dossier :

```
cd /Users/huy/Documents/Perso/ai_context
```

Sur un autre poste, ouvrez le terminal à la racine de votre propre copie du dépôt.

### 1. Valider les décisions 1, 2, 3, 4, 5, 6, 7 et 8 du lot 1, prises sans vous — PR https://github.com/qhuy/ai_context/pull/24

Les décisions sont détaillées plus bas, section « Décisions prises sans vous ». Les lots 2, 3, 4, 5, 6, 7, 8, 9, 10 et 11 reposent dessus.

**Pour accepter** : rien à écrire ici. Vous approuverez la PR du lot 1 en la relisant, à l'action 6.

**Pour refuser la décision 1**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/24, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 1 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni les PR du lot 2 (https://github.com/qhuy/ai_context/pull/25) et du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépendent, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-01, applique le refus de la décision 1 : remplace le choix retenu (les chemins sont relatifs à la racine de l'API (`src/app/`), qui sera `apps/api/` dans un socle généré) par l'option écartée (figer `apps/api/` dans tous les chemins du preset). Ce que demande le refus : les chemins du preset sont réécrits avec `apps/api/` en dur. Pousse la branche. Reporte ensuite la correction sur les branches aic/core-socles-techniques-02 puis aic/core-socles-techniques-03, qui en dépendent, dans cet ordre : fusionne aic/core-socles-techniques-01 dans chacune sans forcer, adapte-les si besoin et pousse-les.
```

**Pour refuser la décision 2**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/24, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 2 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni les PR du lot 2 (https://github.com/qhuy/ai_context/pull/25) et du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépendent, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-01, applique le refus de la décision 2 : remplace le choix retenu (oui, il contrôle les frontières entre couches) par l'option écartée (laisser le contrôle des frontières à la revue humaine). Ce que demande le refus : la commande est retirée et la règle d'architecture ne s'appuie plus que sur la revue. Pousse la branche. Reporte ensuite la correction sur les branches aic/core-socles-techniques-02 puis aic/core-socles-techniques-03, qui en dépendent, dans cet ordre : fusionne aic/core-socles-techniques-01 dans chacune sans forcer, adapte-les si besoin et pousse-les.
```

**Pour refuser la décision 3**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/24, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 3 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni les PR du lot 2 (https://github.com/qhuy/ai_context/pull/25) et du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépendent, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-01, applique le refus de la décision 3 : remplace le choix retenu (les deux sont admis, un seul par projet, nommé dans les règles du scope back ; chaque section du preset décline la règle pour les deux accès) par l'option écartée (retirer asyncpg direct et n'imposer que SQLAlchemy). Ce que demande le refus : le preset n'admet plus que SQLAlchemy, et le lot 8 perd ce choix. Pousse la branche. Reporte ensuite la correction sur les branches aic/core-socles-techniques-02 puis aic/core-socles-techniques-03, qui en dépendent, dans cet ordre : fusionne aic/core-socles-techniques-01 dans chacune sans forcer, adapte-les si besoin et pousse-les.
```

**Pour refuser la décision 4**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/24, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 4 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni les PR du lot 2 (https://github.com/qhuy/ai_context/pull/25) et du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépendent, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-01, applique le refus de la décision 4 : remplace le choix retenu (les migrations sont écrites en SQL à la main ; elles sont vérifiées par un aller-retour `alembic downgrade base` puis `alembic upgrade head`, et chaque requête est exécutée par un test d'intégration contre le schéma migré) par l'option écartée (garder `alembic check` pour tous les projets). Ce que demande le refus : les projets asyncpg direct n'ont plus de vérification de migration prescrite. Pousse la branche. Reporte ensuite la correction sur les branches aic/core-socles-techniques-02 puis aic/core-socles-techniques-03, qui en dépendent, dans cet ordre : fusionne aic/core-socles-techniques-01 dans chacune sans forcer, adapte-les si besoin et pousse-les.
```

**Pour refuser la décision 5**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/24, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 5 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni les PR du lot 2 (https://github.com/qhuy/ai_context/pull/25) et du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépendent, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-01, applique le refus de la décision 5 : remplace le choix retenu (deux commandes bloquantes mesurent chacune son périmètre (`coverage report --include=... --fail-under=80`), et le seuil global est retiré) par l'option écartée (garder aussi le seuil global, ou un seul seuil sur les deux périmètres réunis). Ce que demande le refus : le seuil redevient global et ne garantit plus la couverture des parties sensibles. Pousse la branche. Reporte ensuite la correction sur les branches aic/core-socles-techniques-02 puis aic/core-socles-techniques-03, qui en dépendent, dans cet ordre : fusionne aic/core-socles-techniques-01 dans chacune sans forcer, adapte-les si besoin et pousse-les.
```

**Pour refuser la décision 6**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/24, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 6 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni les PR du lot 2 (https://github.com/qhuy/ai_context/pull/25) et du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépendent, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-01, applique le refus de la décision 6 : remplace le choix retenu (non : la preuve retenue est la non-régression (`BASELINE: preexisting reason=rouge-sur-base-et-branche`), les mêmes tests échouant déjà sur la base, et la CI GitHub reste à faire tourner) par l'option écartée (bloquer le lot jusqu'à une suite entièrement verte). Ce que demande le refus : le lot attend une machine où la suite complète est verte, ou la CI GitHub. Pousse la branche. Reporte ensuite la correction sur les branches aic/core-socles-techniques-02 puis aic/core-socles-techniques-03, qui en dépendent, dans cet ordre : fusionne aic/core-socles-techniques-01 dans chacune sans forcer, adapte-les si besoin et pousse-les.
```

**Pour refuser la décision 7**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/24, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 7 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni les PR du lot 2 (https://github.com/qhuy/ai_context/pull/25) et du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépendent, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-01, applique le refus de la décision 7 : remplace le choix retenu (non, il reste en français, comme les quatre autres presets) par l'option écartée (traduire le preset selon `commit_language`). Ce que demande le refus : il faut traduire ce preset et les quatre autres dans un lot dédié. Pousse la branche. Reporte ensuite la correction sur les branches aic/core-socles-techniques-02 puis aic/core-socles-techniques-03, qui en dépendent, dans cet ordre : fusionne aic/core-socles-techniques-01 dans chacune sans forcer, adapte-les si besoin et pousse-les.
```

**Pour refuser la décision 8**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/24, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 8 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni les PR du lot 2 (https://github.com/qhuy/ai_context/pull/25) et du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépendent, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-01, applique le refus de la décision 8 : remplace le choix retenu (une ligne a été ajoutée au journal de cinq fiches du même périmètre `core` ; aucune fiche d'un autre périmètre n'a été touchée) par l'option écartée (Écrire aussi dans les fiches `product/readme-positioning`, `quality/smoke-test` et `workflow/aic-dev-skill`). Ce que demande le refus : les cinq lignes de journal sont retirées et le contrôle de fraîcheur strict échoue. Pousse la branche. Reporte ensuite la correction sur les branches aic/core-socles-techniques-02 puis aic/core-socles-techniques-03, qui en dépendent, dans cet ordre : fusionne aic/core-socles-techniques-01 dans chacune sans forcer, adapte-les si besoin et pousse-les.
```

**Ensuite** : si vous acceptez, passez à l'action suivante. Si vous refusez, l'agent pousse la correction et les PR concernées se mettent à jour d'elles-mêmes ; relisez-les à l'action 6.

### 2. Valider les décisions 9, 10, 11, 12, 13, 14 et 15 du lot 2, prises sans vous — PR https://github.com/qhuy/ai_context/pull/25

Les décisions sont détaillées plus bas, section « Décisions prises sans vous ». Les lots 3, 4, 5, 6, 7, 8, 9, 10 et 11 reposent dessus.

**Pour accepter** : rien à écrire ici. Vous approuverez la PR du lot 2 en la relisant, à l'action 6.

**Pour refuser la décision 9**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/25, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 9 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni la PR du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépend, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-02, applique le refus de la décision 9 : remplace le choix retenu (iOS et Android seulement) par l'option écartée (viser aussi le web avec une session par cookie). Ce que demande le refus : un second mécanisme de session web est à écrire pour Flutter. Pousse la branche. Reporte ensuite la correction sur la branche aic/core-socles-techniques-03, qui en dépend : fusionne-y aic/core-socles-techniques-02 sans forcer, adapte-la si besoin et pousse-la.
```

**Pour refuser la décision 10**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/25, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 10 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni la PR du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépend, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-02, applique le refus de la décision 10 : remplace le choix retenu (avec openapi-generator-cli (générateur `dart-dio`) et build_runner, dans `packages/api-client/`) par l'option écartée (laisser le générateur au choix du projet). Ce que demande le refus : le preset ne nomme plus d'outil et la vérification « client sans différence » devient manuelle. Pousse la branche. Reporte ensuite la correction sur la branche aic/core-socles-techniques-03, qui en dépend : fusionne-y aic/core-socles-techniques-02 sans forcer, adapte-la si besoin et pousse-la.
```

**Pour refuser la décision 11**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/25, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 11 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni la PR du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépend, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-02, applique le refus de la décision 11 : remplace le choix retenu (par un test d'architecture Dart (`test/architecture_test.dart`)) par l'option écartée (un outil d'analyse tiers). Ce que demande le refus : il faut choisir et maintenir un outil tiers. Pousse la branche. Reporte ensuite la correction sur la branche aic/core-socles-techniques-03, qui en dépend : fusionne-y aic/core-socles-techniques-02 sans forcer, adapte-la si besoin et pousse-la.
```

**Pour refuser la décision 12**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/25, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 12 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni la PR du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépend, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-02, applique le refus de la décision 12 : remplace le choix retenu (mesure par périmètre (application, data, domain, core, auth) avec lcov, plus un rapport complet qui détecte les fichiers jamais chargés par un test) par l'option écartée (un seuil global sur tout le code). Ce que demande le refus : le seuil redevient global. Pousse la branche. Reporte ensuite la correction sur la branche aic/core-socles-techniques-03, qui en dépend : fusionne-y aic/core-socles-techniques-02 sans forcer, adapte-la si besoin et pousse-la.
```

**Pour refuser la décision 13**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/25, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 13 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni la PR du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépend, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-02, applique le refus de la décision 13 : remplace le choix retenu (les chemins `apps/mobile/**` et `**/*.dart` ne sont ajoutés que pour Flutter ; la sortie pour React et Expo reste identique octet pour octet) par l'option écartée (des chemins communs à toutes les technos front). Ce que demande le refus : les projets React et Expo voient leur règle Cursor changer. Pousse la branche. Reporte ensuite la correction sur la branche aic/core-socles-techniques-03, qui en dépend : fusionne-y aic/core-socles-techniques-02 sans forcer, adapte-la si besoin et pousse-la.
```

**Pour refuser la décision 14**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/25, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 14 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni la PR du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépend, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-02, applique le refus de la décision 14 : remplace le choix retenu (non, elles restent en français, comme les autres presets) par l'option écartée (une version anglaise du seul preset Flutter). Ce que demande le refus : il faut traduire tous les presets dans un lot dédié. Pousse la branche. Reporte ensuite la correction sur la branche aic/core-socles-techniques-03, qui en dépend : fusionne-y aic/core-socles-techniques-02 sans forcer, adapte-la si besoin et pousse-la.
```

**Pour refuser la décision 15**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/25, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 15 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni la PR du lot 3 (https://github.com/qhuy/ai_context/pull/26), qui en dépend, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-02, applique le refus de la décision 15 : remplace le choix retenu (non : la preuve retenue est la non-régression (`BASELINE: preexisting reason=rouge-sur-base-et-branche`), et la CI GitHub reste à faire tourner) par l'option écartée (bloquer le lot jusqu'à une suite entièrement verte). Ce que demande le refus : le lot attend une machine où la suite complète est verte, ou la CI GitHub. Pousse la branche. Reporte ensuite la correction sur la branche aic/core-socles-techniques-03, qui en dépend : fusionne-y aic/core-socles-techniques-02 sans forcer, adapte-la si besoin et pousse-la.
```

**Ensuite** : si vous acceptez, passez à l'action suivante. Si vous refusez, l'agent pousse la correction et les PR concernées se mettent à jour d'elles-mêmes ; relisez-les à l'action 6.

### 3. Valider les décisions 16, 17, 18, 19, 20 et 21 du lot 3, prises sans vous — PR https://github.com/qhuy/ai_context/pull/26

Les décisions sont détaillées plus bas, section « Décisions prises sans vous ». Les lots 4, 5, 6, 7, 8, 9, 10 et 11 reposent dessus.

**Pour accepter** : rien à écrire ici.

**Pour refuser la décision 16**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/26, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 16 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-03, applique le refus de la décision 16 : remplace le choix retenu (un marqueur `starter_code_generated: true` écrit dans `.copier-answers.yml`, qui exclut le code de départ des rendus de `copier update`) par l'option écartée (les deux mécanismes proposés par le cahier, `_skip_if_exists` et l'exclusion selon le type d'opération). Ce que demande le refus : il faut un autre mécanisme et refaire le test GEN-3 ; le marqueur, gelé par le manifeste de surface, devra être retiré avant toute publication. Pousse la branche.
```

**Pour refuser la décision 17**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/26, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 17 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-03, applique le refus de la décision 17 : remplace le choix retenu (relever la version minimale à 9.14.3, avec une note dans `MIGRATION.md` et `CHANGELOG.md`) par l'option écartée (garder 9.0.0 sans preuve, ou tester des versions intermédiaires (aucune installation n'était permise pendant le lot)). Ce que demande le refus : il faudra prouver une version plus ancienne par le job `copier-floor`, puis abaisser la version minimale. Pousse la branche.
```

**Pour refuser la décision 18**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/26, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 18 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-03, applique le refus de la décision 18 : remplace le choix retenu (`quality.full_test_cmd: "make -f starter.mk check"`, la même suite que `make check` appelée directement ; le quality gate cite `make check`) par l'option écartée (`make check` comme commande configurée). Ce que demande le refus : le texte de GEN-9 serait respecté à la lettre, mais un projet qui active le code de départ sur un `Makefile` existant aurait une suite fausse. Pousse la branche.
```

**Pour refuser la décision 19**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/26, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 19 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-03, applique le refus de la décision 19 : remplace le choix retenu (ces fichiers sont conservés ; les cibles vivent dans `starter.mk`, à inclure par une ligne `include starter.mk` signalée au projet, et un garde refuse de continuer tant que git pourrait versionner `.env`) par l'option écartée (écraser les fichiers du projet). Ce que demande le refus : l'activation sur un projet existant écraserait son `Makefile` ou son `.gitignore`. Pousse la branche.
```

**Pour refuser la décision 20**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/26, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 20 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-03, applique le refus de la décision 20 : remplace le choix retenu (keycloak 26.8.2 avec le royaume `app`, un client public en connexion avec code et PKCE, les rôles `user` et `admin` et deux utilisateurs d'essai ; PostgreSQL 18.7 crée la base `app_test` ; toutes les valeurs commencent par `dev-only-`) par l'option écartée (un faux fournisseur OpenID Connect). Ce que demande le refus : le lot 2 du cahier devra remplacer le service et le dossier `infra/idp/`. Pousse la branche.
```

**Pour refuser la décision 21**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://github.com/qhuy/ai_context/pull/26, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 21 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/core-socles-techniques-03, applique le refus de la décision 21 : remplace le choix retenu (un dossier source par techno, `template/apps/{% if back_tech == '<techno>' %}api{% endif %}/`, que Copier saute quand son nom se rend vide ; chaque dossier contient pour l'instant un `Makefile` provisoire) par l'option écartée (un `Makefile.jinja` rempli de conditions par techno). Ce que demande le refus : les lots des socles de techno devront fixer une autre convention. Pousse la branche.
```

**Ensuite** : si vous acceptez, passez à l'action suivante. Si vous refusez, l'agent pousse la correction et les PR concernées se mettent à jour d'elles-mêmes.

### 4. Vérifier avant de fusionner la PR du lot 1 — PR https://github.com/qhuy/ai_context/pull/24

Ouvrez la PR https://github.com/qhuy/ai_context/pull/24 et vérifiez : relancer la CI de la PR une fois la facturation GitHub réglée, et vérifier qu'elle est verte : https://github.com/qhuy/ai_context/pull/24 ; faire relire les règles Python par un praticien de la techno : `template/.ai/rules/tech-python.md.jinja`.

**Ensuite** : si tout tient, passez à l'action suivante. Sinon, ne fusionnez pas cette PR : écrivez-y en commentaire ce que vous avez constaté.

### 5. Vérifier avant de fusionner la PR du lot 2 — PR https://github.com/qhuy/ai_context/pull/25

Ouvrez la PR https://github.com/qhuy/ai_context/pull/25 et vérifiez : relire et fusionner d'abord la PR du lot 01, dont cette branche part : https://github.com/qhuy/ai_context/pull/24 ; relancer la CI de la PR une fois la facturation GitHub réglée, et vérifier qu'elle est verte : https://github.com/qhuy/ai_context/pull/25 ; faire relire les règles Flutter par un praticien, et rejouer sur une machine équipée les commandes non exécutées (`flutter analyze`, `flutter test --coverage`, `osv-scanner scan source --lockfile=pubspec.lock`).

**Ensuite** : si tout tient, passez à l'action suivante. Sinon, ne fusionnez pas cette PR : écrivez-y en commentaire ce que vous avez constaté.

### 6. Relire puis fusionner 2 PR, dans cet ordre : lot 1 (https://github.com/qhuy/ai_context/pull/24), puis lot 2 (https://github.com/qhuy/ai_context/pull/25)

- **Lot 1 — Lot 7 du cahier — preset de règles Python et valeur python** : ouvrez https://github.com/qhuy/ai_context/pull/24, relisez les fichiers modifiés, approuvez la PR, puis fusionnez-la dans `claude/exciting-mayer-rfk4er` avec le bouton de fusion de l'hébergeur, en mode « merge », qui garde les commits (ni « squash » ni « rebase » : les PR qui partent de cette branche ne se mettraient plus à jour d'elles-mêmes).
- **Lot 2 — Lot 9 du cahier — preset de règles Flutter et valeur flutter** : seulement après la fusion du lot 1. Cette PR part de sa branche et montre aussi son code tant qu'il n'est pas fusionné ; après cette fusion, elle se met à jour d'elle-même, sans geste de votre part. Ouvrez https://github.com/qhuy/ai_context/pull/25, relisez les fichiers modifiés, approuvez la PR, puis fusionnez-la dans `claude/exciting-mayer-rfk4er` avec le bouton de fusion de l'hébergeur, en mode « merge », qui garde les commits (ni « squash » ni « rebase » : les PR qui partent de cette branche ne se mettraient plus à jour d'elles-mêmes).

**Ensuite** : le code de ces lots est dans `claude/exciting-mayer-rfk4er`. Aucun agent ne fusionne à votre place.

### 7. Reprendre le lot 3, resté non abouti — PR en brouillon https://github.com/qhuy/ai_context/pull/26

Raison : après six revues croisées, Codex signale encore un défaut mineur : la déduction du profil de conformité ne lit pas vraiment le YAML du contrat ; le nombre de défauts ouverts n'a pas baissé deux rondes de suite (1, 1 puis 1) : `aic.sh dev round` a classé le lot non abouti, et la PR est ouverte en brouillon.

Premier geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui :

```
Sur la branche aic/core-socles-techniques-03, reprends le lot socles-techniques-03, resté non abouti : corriger le défaut sur la branche `aic/core-socles-techniques-03`, dans une session ordinaire : lire `apps/api/openapi.yaml` avec un vrai analyseur YAML, ou exiger `CONFORMANCE_PROFILE` quand le contrat n'est pas écrit en blocs, et ajouter les trois contre-exemples au volet GEN-5 de `tests/unit/test-starter-engine.sh` ; puis soumettre de nouveau à Codex ; ou garder la PR #26 en l'état : écrire à une session ouverte avec l'option allumée « Le lot socles-techniques-03 du chantier 2026-11-26-socles-techniques est gardé tel quel, passe-le livré » ; il passe alors `delivered` avec ses décisions à valider, et les lots 04 à 11 peuvent partir. Pousse la branche.
```

Deuxième geste : relisez la PR https://github.com/qhuy/ai_context/pull/26. Si elle vous convient, sortez-la du brouillon, approuvez-la, puis fusionnez-la dans `claude/exciting-mayer-rfk4er`. Sinon, fermez-la : le lot est abandonné.

Troisième geste : si vous gardez la PR, écrivez à la même session, pour que les lots qui en dépendent puissent repartir :

```
Sur la branche de suivi aic/batch-2026-11-26-socles-techniques, inscris le lot socles-techniques-03 comme livré : j'en garde la PR. Suis la procédure .ai/workflows/dev-chantier.md, section « Relance demandée par l'opérateur ».
```

**Ensuite** : le lot compte comme livré ; un lot qui en dépend se relance alors par son action, plus bas.

### 8. Relancer le lot 4, qui n'a pas démarré : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : Docker (fournisseur d'identité de développement et suite de conformité). Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter)

Faites-le seulement quand le lot 3 est livré, par les actions ci-dessus.

Premier geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent avec l'option du chantier autonome allumée. Lancez-la bien à la racine du dépôt, pas dans le dossier de travail du lot : l'agent retrouve seul le travail conservé, grâce au fichier de lot. La commande `hostname` affiche le nom du poste sur lequel vous êtes.

```
AI_CONTEXT_DEV_UNATTENDED=1 claude
```

Avec Codex : `AI_CONTEXT_DEV_UNATTENDED=1 codex`.

Deuxième geste : écrivez-lui :

```
Relance le lot socles-techniques-04 du chantier 2026-11-26-socles-techniques.
```

**Ensuite** : l'agent démarre le lot, ouvre sa PR s'il aboutit, puis met à jour ce compte rendu et la PR de suivi ; s'il n'aboutit pas, le compte rendu mis à jour en donne la raison et la suite. Vous n'avez rien à surveiller pendant ce temps : relisez la PR de suivi quand l'agent vous dit avoir fini. Relisez la nouvelle PR comme à l'action 6.

### 9. Relancer le lot 5, qui n'a pas démarré : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : Go et Docker. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter)

Faites-le seulement quand le lot 4 est livré, par les actions ci-dessus.

Premier geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent avec l'option du chantier autonome allumée. Lancez-la bien à la racine du dépôt, pas dans le dossier de travail du lot : l'agent retrouve seul le travail conservé, grâce au fichier de lot. La commande `hostname` affiche le nom du poste sur lequel vous êtes.

```
AI_CONTEXT_DEV_UNATTENDED=1 claude
```

Avec Codex : `AI_CONTEXT_DEV_UNATTENDED=1 codex`.

Deuxième geste : écrivez-lui :

```
Relance le lot socles-techniques-05 du chantier 2026-11-26-socles-techniques.
```

**Ensuite** : l'agent démarre le lot, ouvre sa PR s'il aboutit, puis met à jour ce compte rendu et la PR de suivi ; s'il n'aboutit pas, le compte rendu mis à jour en donne la raison et la suite. Vous n'avez rien à surveiller pendant ce temps : relisez la PR de suivi quand l'agent vous dit avoir fini. Relisez la nouvelle PR comme à l'action 6.

### 10. Relancer le lot 6, qui n'a pas démarré : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : Node (présent) et le socle back du lot 3. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter)

Faites-le seulement quand le lot 5 est livré, par les actions ci-dessus.

Premier geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent avec l'option du chantier autonome allumée. Lancez-la bien à la racine du dépôt, pas dans le dossier de travail du lot : l'agent retrouve seul le travail conservé, grâce au fichier de lot. La commande `hostname` affiche le nom du poste sur lequel vous êtes.

```
AI_CONTEXT_DEV_UNATTENDED=1 claude
```

Avec Codex : `AI_CONTEXT_DEV_UNATTENDED=1 codex`.

Deuxième geste : écrivez-lui :

```
Relance le lot socles-techniques-06 du chantier 2026-11-26-socles-techniques.
```

**Ensuite** : l'agent démarre le lot, ouvre sa PR s'il aboutit, puis met à jour ce compte rendu et la PR de suivi ; s'il n'aboutit pas, le compte rendu mis à jour en donne la raison et la suite. Vous n'avez rien à surveiller pendant ce temps : relisez la PR de suivi quand l'agent vous dit avoir fini. Relisez la nouvelle PR comme à l'action 6.

### 11. Relancer le lot 7, qui n'a pas démarré : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : .NET (présent) et Docker. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter)

Faites-le seulement quand le lot 6 est livré, par les actions ci-dessus.

Premier geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent avec l'option du chantier autonome allumée. Lancez-la bien à la racine du dépôt, pas dans le dossier de travail du lot : l'agent retrouve seul le travail conservé, grâce au fichier de lot. La commande `hostname` affiche le nom du poste sur lequel vous êtes.

```
AI_CONTEXT_DEV_UNATTENDED=1 claude
```

Avec Codex : `AI_CONTEXT_DEV_UNATTENDED=1 codex`.

Deuxième geste : écrivez-lui :

```
Relance le lot socles-techniques-07 du chantier 2026-11-26-socles-techniques.
```

**Ensuite** : l'agent démarre le lot, ouvre sa PR s'il aboutit, puis met à jour ce compte rendu et la PR de suivi ; s'il n'aboutit pas, le compte rendu mis à jour en donne la raison et la suite. Vous n'avez rien à surveiller pendant ce temps : relisez la PR de suivi quand l'agent vous dit avoir fini. Relisez la nouvelle PR comme à l'action 6.

### 12. Relancer le lot 8, qui n'a pas démarré : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : Node (présent) et le socle back du lot 3. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter)

Faites-le seulement quand le lot 7 est livré, par les actions ci-dessus.

Premier geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent avec l'option du chantier autonome allumée. Lancez-la bien à la racine du dépôt, pas dans le dossier de travail du lot : l'agent retrouve seul le travail conservé, grâce au fichier de lot. La commande `hostname` affiche le nom du poste sur lequel vous êtes.

```
AI_CONTEXT_DEV_UNATTENDED=1 claude
```

Avec Codex : `AI_CONTEXT_DEV_UNATTENDED=1 codex`.

Deuxième geste : écrivez-lui :

```
Relance le lot socles-techniques-08 du chantier 2026-11-26-socles-techniques.
```

**Ensuite** : l'agent démarre le lot, ouvre sa PR s'il aboutit, puis met à jour ce compte rendu et la PR de suivi ; s'il n'aboutit pas, le compte rendu mis à jour en donne la raison et la suite. Vous n'avez rien à surveiller pendant ce temps : relisez la PR de suivi quand l'agent vous dit avoir fini. Relisez la nouvelle PR comme à l'action 6.

### 13. Relancer le lot 9, qui n'a pas démarré : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : uv et Docker. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter)

Faites-le seulement quand le lot 8 est livré, par les actions ci-dessus.

Premier geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent avec l'option du chantier autonome allumée. Lancez-la bien à la racine du dépôt, pas dans le dossier de travail du lot : l'agent retrouve seul le travail conservé, grâce au fichier de lot. La commande `hostname` affiche le nom du poste sur lequel vous êtes.

```
AI_CONTEXT_DEV_UNATTENDED=1 claude
```

Avec Codex : `AI_CONTEXT_DEV_UNATTENDED=1 codex`.

Deuxième geste : écrivez-lui :

```
Relance le lot socles-techniques-09 du chantier 2026-11-26-socles-techniques.
```

**Ensuite** : l'agent démarre le lot, ouvre sa PR s'il aboutit, puis met à jour ce compte rendu et la PR de suivi ; s'il n'aboutit pas, le compte rendu mis à jour en donne la raison et la suite. Vous n'avez rien à surveiller pendant ce temps : relisez la PR de suivi quand l'agent vous dit avoir fini. Relisez la nouvelle PR comme à l'action 6.

### 14. Relancer le lot 10, qui n'a pas démarré : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : Flutter et Docker. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter)

Faites-le seulement quand le lot 9 est livré, par les actions ci-dessus.

Premier geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent avec l'option du chantier autonome allumée. Lancez-la bien à la racine du dépôt, pas dans le dossier de travail du lot : l'agent retrouve seul le travail conservé, grâce au fichier de lot. La commande `hostname` affiche le nom du poste sur lequel vous êtes.

```
AI_CONTEXT_DEV_UNATTENDED=1 claude
```

Avec Codex : `AI_CONTEXT_DEV_UNATTENDED=1 codex`.

Deuxième geste : écrivez-lui :

```
Relance le lot socles-techniques-10 du chantier 2026-11-26-socles-techniques.
```

**Ensuite** : l'agent démarre le lot, ouvre sa PR s'il aboutit, puis met à jour ce compte rendu et la PR de suivi ; s'il n'aboutit pas, le compte rendu mis à jour en donne la raison et la suite. Vous n'avez rien à surveiller pendant ce temps : relisez la PR de suivi quand l'agent vous dit avoir fini. Relisez la nouvelle PR comme à l'action 6.

### 15. Relancer le lot 11, qui n'a pas démarré : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : tous les outils des lots 3 à 10. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter)

Faites-le seulement quand le lot 10 est livré, par les actions ci-dessus.

Premier geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent avec l'option du chantier autonome allumée. Lancez-la bien à la racine du dépôt, pas dans le dossier de travail du lot : l'agent retrouve seul le travail conservé, grâce au fichier de lot. La commande `hostname` affiche le nom du poste sur lequel vous êtes.

```
AI_CONTEXT_DEV_UNATTENDED=1 claude
```

Avec Codex : `AI_CONTEXT_DEV_UNATTENDED=1 codex`.

Deuxième geste : écrivez-lui :

```
Relance le lot socles-techniques-11 du chantier 2026-11-26-socles-techniques.
```

**Ensuite** : l'agent démarre le lot, ouvre sa PR s'il aboutit, puis met à jour ce compte rendu et la PR de suivi ; s'il n'aboutit pas, le compte rendu mis à jour en donne la raison et la suite. Vous n'avez rien à surveiller pendant ce temps : relisez la PR de suivi quand l'agent vous dit avoir fini. Relisez la nouvelle PR comme à l'action 6.

### 16. Mettre à jour la PR de suivi — PR https://github.com/qhuy/ai_context/pull/23

Le projet ne déclare pas de commande qui le fasse (clé `delivery.pr_update_cmd` de sa configuration). Dans le terminal ouvert à la racine du dépôt :

```
git fetch origin
git worktree add --detach ../suivi-2026-11-26-socles-techniques origin/aic/batch-2026-11-26-socles-techniques
AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev report ../suivi-2026-11-26-socles-techniques/.docs/batches/2026-11-26-socles-techniques --pr-body
git worktree remove ../suivi-2026-11-26-socles-techniques
```

Copiez tout ce qu'affiche la troisième commande dans la description de https://github.com/qhuy/ai_context/pull/23, enregistrez, puis sortez-la du brouillon avec le bouton de l'hébergeur prévu pour cela. La dernière commande retire la copie temporaire de la branche de suivi.

**Ensuite** : la PR de suivi annonce les actions de ce compte rendu.

### 17. Fusionner la PR de suivi, en dernier — PR https://github.com/qhuy/ai_context/pull/23

Faites-le quand chaque PR de lot est fusionnée ou fermée, et que chaque lot non livré est relancé ou abandonné. Abandonner un lot, c'est fermer sa PR s'il en a une ; sinon, il n'y a rien à faire. Ouvrez https://github.com/qhuy/ai_context/pull/23 : elle ne contient que le dossier `.docs/batches/2026-11-26-socles-techniques`, jamais de code. Approuvez-la, puis fusionnez-la dans `claude/exciting-mayer-rfk4er`.

**Ensuite** : l'historique du chantier entre dans `claude/exciting-mayer-rfk4er`, et le chantier est clos.

## Décisions prises sans vous

### Décision 1 — lot 1

- La question : Où se trouvent les dossiers décrits par le preset ?
- Le choix retenu : Les chemins sont relatifs à la racine de l'API (`src/app/`), qui sera `apps/api/` dans un socle généré.
- Pourquoi : Le preset sert aussi aux projets sans socle de code.
- L'option écartée : Figer `apps/api/` dans tous les chemins du preset.
- Si vous refusez : Les chemins du preset sont réécrits avec `apps/api/` en dur.
- Où le voir : `template/.ai/rules/tech-python.md.jinja`, https://github.com/qhuy/ai_context/pull/24

### Décision 2 — lot 1

- La question : Faut-il citer `import-linter` comme commande bloquante, alors qu'il n'est pas dans la ligne Python du § 7 ?
- Le choix retenu : Oui, il contrôle les frontières entre couches.
- Pourquoi : La règle d'architecture impose un contrôle automatique des frontières, que la revue seule ne garantit pas.
- L'option écartée : Laisser le contrôle des frontières à la revue humaine.
- Si vous refusez : La commande est retirée et la règle d'architecture ne s'appuie plus que sur la revue.
- Où le voir : `template/.ai/rules/tech-python.md.jinja`, https://github.com/qhuy/ai_context/pull/24

### Décision 3 — lot 1

- La question : SQLAlchemy 2 asynchrone ou asyncpg ?
- Le choix retenu : Les deux sont admis, un seul par projet, nommé dans les règles du scope back ; chaque section du preset décline la règle pour les deux accès.
- Pourquoi : Le cahier renvoie ce choix au lot 8, celui du code de départ.
- L'option écartée : Retirer asyncpg direct et n'imposer que SQLAlchemy.
- Si vous refusez : Le preset n'admet plus que SQLAlchemy, et le lot 8 perd ce choix.
- Où le voir : `template/.ai/rules/tech-python.md.jinja`, https://github.com/qhuy/ai_context/pull/24

### Décision 4 — lot 1

- La question : Comment vérifier les migrations quand le projet utilise asyncpg direct, sans modèles SQLAlchemy ?
- Le choix retenu : Les migrations sont écrites en SQL à la main ; elles sont vérifiées par un aller-retour `alembic downgrade base` puis `alembic upgrade head`, et chaque requête est exécutée par un test d'intégration contre le schéma migré.
- Pourquoi : `alembic check` compare la base à des modèles SQLAlchemy, absents dans ce cas.
- L'option écartée : Garder `alembic check` pour tous les projets.
- Si vous refusez : Les projets asyncpg direct n'ont plus de vérification de migration prescrite.
- Où le voir : `template/.ai/rules/tech-python.md.jinja`, https://github.com/qhuy/ai_context/pull/24

### Décision 5 — lot 1

- La question : Comment imposer 80 % de couverture sur la logique métier et l'authentification ?
- Le choix retenu : Deux commandes bloquantes mesurent chacune son périmètre (`coverage report --include=... --fail-under=80`), et le seuil global est retiré.
- Pourquoi : Un seuil global laisse une bonne couverture ailleurs masquer une couverture faible des parties sensibles.
- L'option écartée : Garder aussi le seuil global, ou un seul seuil sur les deux périmètres réunis.
- Si vous refusez : Le seuil redevient global et ne garantit plus la couverture des parties sensibles.
- Où le voir : `template/.ai/rules/tech-python.md.jinja`, https://github.com/qhuy/ai_context/pull/24

### Décision 6 — lot 1

- La question : Le critère « suite complète verte » du § 10 peut-il être tenu sur ce poste ?
- Le choix retenu : Non : la preuve retenue est la non-régression (`BASELINE: preexisting reason=rouge-sur-base-et-branche`), les mêmes tests échouant déjà sur la base, et la CI GitHub reste à faire tourner.
- Pourquoi : Les échecs viennent du poste Windows (plantage de `grep`, outils absents), pas du lot.
- L'option écartée : Bloquer le lot jusqu'à une suite entièrement verte.
- Si vous refusez : Le lot attend une machine où la suite complète est verte, ou la CI GitHub.
- Où le voir : https://github.com/qhuy/ai_context/pull/24

### Décision 7 — lot 1

- La question : Le preset doit-il suivre la langue choisie par `commit_language` ?
- Le choix retenu : Non, il reste en français, comme les quatre autres presets.
- Pourquoi : La décision D12 vise la documentation du projet généré par les socles de code, pas les règles.
- L'option écartée : Traduire le preset selon `commit_language`.
- Si vous refusez : Il faut traduire ce preset et les quatre autres dans un lot dédié.
- Où le voir : `.docs/features/core/tech-python-preset.md` (Décisions), https://github.com/qhuy/ai_context/pull/24

### Décision 8 — lot 1

- La question : Comment satisfaire le contrôle strict de fraîcheur, qui demande de noter le changement dans les fiches qui partagent les fichiers touchés ?
- Le choix retenu : Une ligne a été ajoutée au journal de cinq fiches du même périmètre `core` ; aucune fiche d'un autre périmètre n'a été touchée.
- Pourquoi : C'est le geste prévu par le contrôle, sans sortir du périmètre du lot.
- L'option écartée : Écrire aussi dans les fiches `product/readme-positioning`, `quality/smoke-test` et `workflow/aic-dev-skill`.
- Si vous refusez : Les cinq lignes de journal sont retirées et le contrôle de fraîcheur strict échoue.
- Où le voir : journaux `.docs/features/core/*.worklog.md`, https://github.com/qhuy/ai_context/pull/24

### Décision 9 — lot 2

- La question : Quelles plateformes le preset Flutter vise-t-il ?
- Le choix retenu : iOS et Android seulement.
- Pourquoi : La bibliothèque de connexion retenue (flutter_appauth) ne fonctionne pas sur le web, et le protocole d'authentification ne prévoit pas de second mécanisme.
- L'option écartée : Viser aussi le web avec une session par cookie.
- Si vous refusez : Un second mécanisme de session web est à écrire pour Flutter.
- Où le voir : `template/.ai/rules/tech-flutter.md.jinja`, https://github.com/qhuy/ai_context/pull/25

### Décision 10 — lot 2

- La question : Comment générer le client d'API ?
- Le choix retenu : Avec openapi-generator-cli (générateur `dart-dio`) et build_runner, dans `packages/api-client/`.
- Pourquoi : Un seul outil nommé rend la règle vérifiable et le socle du lot 10 reproductible.
- L'option écartée : Laisser le générateur au choix du projet.
- Si vous refusez : Le preset ne nomme plus d'outil et la vérification « client sans différence » devient manuelle.
- Où le voir : `template/.ai/rules/tech-flutter.md.jinja`, https://github.com/qhuy/ai_context/pull/25

### Décision 11 — lot 2

- La question : Comment contrôler les frontières entre features ?
- Le choix retenu : Par un test d'architecture Dart (`test/architecture_test.dart`).
- Pourquoi : Il tourne avec `flutter test`, sans dépendance supplémentaire.
- L'option écartée : Un outil d'analyse tiers.
- Si vous refusez : Il faut choisir et maintenir un outil tiers.
- Où le voir : `template/.ai/rules/tech-flutter.md.jinja`, https://github.com/qhuy/ai_context/pull/25

### Décision 12 — lot 2

- La question : Comment imposer 80 % de couverture sur le métier et l'authentification ?
- Le choix retenu : Mesure par périmètre (application, data, domain, core, auth) avec lcov, plus un rapport complet qui détecte les fichiers jamais chargés par un test.
- Pourquoi : Un seuil global laisse une bonne couverture ailleurs masquer une couverture faible des parties sensibles.
- L'option écartée : Un seuil global sur tout le code.
- Si vous refusez : Le seuil redevient global.
- Où le voir : `template/.ai/rules/tech-flutter.md.jinja`, https://github.com/qhuy/ai_context/pull/25

### Décision 13 — lot 2

- La question : Comment étendre la règle Cursor `front.mdc` à Flutter ?
- Le choix retenu : Les chemins `apps/mobile/**` et `**/*.dart` ne sont ajoutés que pour Flutter ; la sortie pour React et Expo reste identique octet pour octet.
- Pourquoi : Ne rien changer pour les projets existants.
- L'option écartée : Des chemins communs à toutes les technos front.
- Si vous refusez : Les projets React et Expo voient leur règle Cursor changer.
- Où le voir : `template/.cursor/rules/front.mdc.jinja`, https://github.com/qhuy/ai_context/pull/25

### Décision 14 — lot 2

- La question : Les règles Flutter doivent-elles suivre la langue choisie par `commit_language` ?
- Le choix retenu : Non, elles restent en français, comme les autres presets.
- Pourquoi : La décision D12 vise la documentation du projet généré par les socles de code, pas les règles.
- L'option écartée : Une version anglaise du seul preset Flutter.
- Si vous refusez : Il faut traduire tous les presets dans un lot dédié.
- Où le voir : `.docs/features/core/tech-flutter-preset.md` (Décisions), https://github.com/qhuy/ai_context/pull/25

### Décision 15 — lot 2

- La question : Le critère « suite complète verte » du § 10 peut-il être tenu sur ce poste ?
- Le choix retenu : Non : la preuve retenue est la non-régression (`BASELINE: preexisting reason=rouge-sur-base-et-branche`), et la CI GitHub reste à faire tourner.
- Pourquoi : Les échecs viennent du poste Windows (plantage de `grep`, outils absents), pas du lot.
- L'option écartée : Bloquer le lot jusqu'à une suite entièrement verte.
- Si vous refusez : Le lot attend une machine où la suite complète est verte, ou la CI GitHub.
- Où le voir : https://github.com/qhuy/ai_context/pull/25

### Décision 16 — lot 3

- La question : par quel mécanisme Copier le code de départ n'est-il généré qu'une seule fois (GEN-3) ?
- Le choix retenu : un marqueur `starter_code_generated: true` écrit dans `.copier-answers.yml`, qui exclut le code de départ des rendus de `copier update`.
- Pourquoi : un essai réel sur Copier 9.14.3 a montré que `_skip_if_exists` recrée un fichier supprimé et que l'exclusion selon le type d'opération ne crée rien quand on active `starter_code` à la mise à jour ; le marqueur passe les trois scénarios sur deux passes, sans `.rej`.
- L'option écartée : les deux mécanismes proposés par le cahier, `_skip_if_exists` et l'exclusion selon le type d'opération.
- Si vous refusez : il faut un autre mécanisme et refaire le test GEN-3 ; le marqueur, gelé par le manifeste de surface, devra être retiré avant toute publication.
- Où le voir : `copier.yml` (variables `starter_render` et `starter_present`), `template/{{ _copier_conf.answers_file }}.jinja`, fiche `core/starter-engine`, PR https://github.com/qhuy/ai_context/pull/26.

### Décision 17 — lot 3

- La question : faut-il garder Copier 9.0.0 comme version minimale ?
- Le choix retenu : relever la version minimale à 9.14.3, avec une note dans `MIGRATION.md` et `CHANGELOG.md`.
- Pourquoi : Codex a montré, sources de Copier 9.0.0 à l'appui, que cette version ne rend pas le Jinja des exclusions ; toutes les règles conditionnelles du gabarit, déjà présentes avant ce lot, y seraient lues mot pour mot. 9.14.3 est la seule version prouvée.
- L'option écartée : garder 9.0.0 sans preuve, ou tester des versions intermédiaires (aucune installation n'était permise pendant le lot).
- Si vous refusez : il faudra prouver une version plus ancienne par le job `copier-floor`, puis abaisser la version minimale.
- Où le voir : `copier.yml` ligne 11, `MIGRATION.md`, `.github/workflows/starters-matrix.yml` (job `copier-floor`).

### Décision 18 — lot 3

- La question : quelle commande de suite complète configurer, sachant qu'un projet peut avoir gardé son propre `Makefile` ?
- Le choix retenu : `quality.full_test_cmd: "make -f starter.mk check"`, la même suite que `make check` appelée directement ; le quality gate cite `make check`.
- Pourquoi : un `Makefile` conservé peut n'avoir aucune cible `check`, ou une cible qui réussit sans rien contrôler ; la commande directe exécute toujours les contrôles du code de départ.
- L'option écartée : `make check` comme commande configurée.
- Si vous refusez : le texte de GEN-9 serait respecté à la lettre, mais un projet qui active le code de départ sur un `Makefile` existant aurait une suite fausse.
- Où le voir : `template/.ai/config.yml.jinja`, `template/.ai/quality/QUALITY_GATE.md.jinja`, scénarios `s3b` et `s3c` du test.

### Décision 19 — lot 3

- La question : comment activer le code de départ sur un projet qui a déjà son `Makefile` ou son `.gitignore` ?
- Le choix retenu : ces fichiers sont conservés ; les cibles vivent dans `starter.mk`, à inclure par une ligne `include starter.mk` signalée au projet, et un garde refuse de continuer tant que git pourrait versionner `.env`.
- Pourquoi : sans protection, Copier écraserait le fichier du projet puis produirait un `.rej`.
- L'option écartée : écraser les fichiers du projet.
- Si vous refusez : l'activation sur un projet existant écraserait son `Makefile` ou son `.gitignore`.
- Où le voir : `template/starter.mk` (cible `env-guard`), `copier.yml` (`_skip_if_exists` et messages), `template/.github/workflows/app-ci.yml`.

### Décision 20 — lot 3

- La question : quel fournisseur d'identité de développement déclarer dès ce lot (GEN-6) ?
- Le choix retenu : Keycloak 26.8.2 avec le royaume `app`, un client public en connexion avec code et PKCE, les rôles `user` et `admin` et deux utilisateurs d'essai ; PostgreSQL 18.7 crée la base `app_test` ; toutes les valeurs commencent par `dev-only-`.
- Pourquoi : c'est un vrai fournisseur OpenID Connect, cité par la décision D5 du cahier, avec des données d'essai importables, ce qui prouve GEN-6 en réel.
- L'option écartée : un faux fournisseur OpenID Connect.
- Si vous refusez : le lot 2 du cahier devra remplacer le service et le dossier `infra/idp/`.
- Où le voir : `template/infra/compose.yaml`, `template/infra/idp/realm-app.json`.

### Décision 21 — lot 3

- La question : comment ne rendre qu'une seule techno sous `apps/api`, convention attendue par les lots suivants ?
- Le choix retenu : un dossier source par techno, `template/apps/{% if back_tech == '<techno>' %}api{% endif %}/`, que Copier saute quand son nom se rend vide ; chaque dossier contient pour l'instant un `Makefile` provisoire.
- Pourquoi : une seule arborescence à documenter, et aucun gabarit Jinja dans le code.
- L'option écartée : un `Makefile.jinja` rempli de conditions par techno.
- Si vous refusez : les lots des socles de techno devront fixer une autre convention.
- Où le voir : `template/apps/`, fiche `core/starter-engine`.

## Lot par lot

### Lot 1 — Lot 7 du cahier — preset de règles Python et valeur python — Livré avec des décisions à valider — PR https://github.com/qhuy/ai_context/pull/24

- Ce qui est fait : le preset de règles `tech-python.md` est écrit sur les dix sections du socle commun, avec la pile du § 7 (FastAPI, Pydantic v2, SQLAlchemy 2 asynchrone ou asyncpg, Alembic, pytest, ruff, mypy strict, uv, pip-audit) ; la question `back_tech` accepte la valeur `python`, avec une exclusion qui retombe sur `tech_profile` pour les projets existants ; l'index et le README du projet généré, `docs/variables.md`, `README.md`, `MIGRATION.md`, `CHANGELOG.md` et un nouvel exemple `examples/backend-python.yml` décrivent la nouvelle valeur ; le smoke-test, le contrôle de dérive du dogfood et le manifeste de surface connaissent la nouvelle valeur.
- Vérifié : le test des presets est vert : rendus Python seul, avec React, avec Expo et sans front, valeur forcée sur question sautée, et mise à jour depuis v1.20.0 avec et sans la valeur `python`, sans fichier `.rej` ; le manifeste de surface, le contrôle strict de la fiche, le contrôle de dérive et le contrôle de fraîcheur des fiches sont verts ; la non-régression compare la base et la branche : les mêmes tests échouent des deux côtés, pour des raisons propres à ce poste Windows ; codex (gpt-6-astra, niveau élevé) a rendu « go avec réserves » en deux rondes sur la revue adverse ; son constat majeur (des scénarios de mise à jour qui pouvaient réussir sans que la mise à jour ait abouti) est corrigé ; la revue de complétude Codex (seconde question du § 11.2) a relevé quatre manques puis quatre autres ; tous sont corrigés ou réfutés, et elle conclut « rien à ajouter » à la troisième ronde. La revue adverse du delta de correction rend « go avec réserves », sans défaut ouvert ; la seconde mise à jour du même projet migré vers Python, et la comparaison exhaustive des règles rendues sur 18 cas de la matrice, sont testées et vertes.
- Non vérifié : le smoke-test complet n'a pas tourné sur ce poste (plantage de `grep` sous Windows) ; le bloc ajouté a été vérifié à la main ; la CI GitHub n'a pas tourné : aucun job ne démarre tant que la facturation du compte est en échec ; les règles Python n'ont pas été relues par un praticien de la techno.
- Décisions à valider : décisions 1, 2, 3, 4, 5, 6, 7 et 8.
- Rondes de correction : 6.
- Besoin signalé hors du lot, non traité : les fiches `product/readme-positioning`, `quality/smoke-test` et `workflow/aic-dev-skill` partagent des fichiers touchés par ce lot ; elles n'ont pas été modifiées, faute de droit sur leur périmètre.
- Fichier de lot : `socles-techniques-01.md`.

### Lot 2 — Lot 9 du cahier — preset de règles Flutter et valeur flutter — Livré avec des décisions à valider — PR https://github.com/qhuy/ai_context/pull/25

- Ce qui est fait : le preset de règles `tech-flutter.md` est écrit sur les dix sections du socle commun, avec la pile du § 7, une couverture mesurée par périmètre, un contrôle des vulnérabilités et un client d'API généré ; la question `front_tech` accepte la valeur `flutter`, avec une exclusion qui retombe sur `tech_profile` pour les projets existants ; la règle Cursor `front.mdc` prend en compte Flutter sans rien changer pour React et Expo ; l'index et le README du projet généré, `docs/variables.md`, `README.md`, `MIGRATION.md`, `CHANGELOG.md`, un nouvel exemple `examples/mobile-go-flutter.yml`, le smoke-test et le contrôle de dérive connaissent la nouvelle valeur.
- Vérifié : le test des presets est vert : 25 rendus comparés exhaustivement aux règles attendues, mises à jour en deux passes sur le même projet sans fichier `.rej`, y compris avec un profil minimal ; le manifeste de surface, le contrôle strict de la fiche, le contrôle de dérive et le contrôle de fraîcheur des fiches sont verts ; la non-régression est identique à la base ; codex (gpt-6-astra, niveau élevé) a rendu « go avec réserves » sans défaut ouvert sur la revue adverse, et « rien à ajouter » sur la revue de complétude, en sept rondes chacune.
- Non vérifié : les outils Flutter (dart, flutter, lcov, osv-scanner, openapi-generator-cli) sont absents du poste : les commandes du preset n'ont été vérifiées que par simulation ; le smoke-test complet n'a pas tourné sur ce poste, et la CI GitHub n'a pas tourné (facturation du compte en échec) ; les règles n'ont pas été relues par un praticien Flutter.
- Décisions à valider : décisions 9, 10, 11, 12, 13, 14 et 15.
- Rondes de correction : 14.
- Fichier de lot : `socles-techniques-02.md`.

### Lot 3 — Lot 1 du cahier — mécanique de génération du code de départ — Non livré, à reprendre

- Ce qui est fait : la question `starter_code` (oui ou non, non par défaut) est ajoutée ; elle n'est posée que si une techno back ou front est choisie ; avec `starter_code=true`, le projet reçoit une arborescence fixe : `apps/api` et son contrat, `apps/web` ou `apps/mobile`, `packages/api-client`, `infra/` avec PostgreSQL et Keycloak, `Makefile` et `starter.mk`, `.env.example`, `.gitignore`, `docs/starter.md`, la CI applicative, dependabot et trois fiches de scope ; le code de départ n'est généré qu'une seule fois : un marqueur dans `.copier-answers.yml` empêche `copier update` de le réécrire, de recréer un fichier supprimé ou de produire un `.rej` ; `make check` enchaîne les contrôles dans l'ordre et s'arrête au premier échec : garde `.env`, lint, tests, dérive du contrat, construction, audit et conformité ; les services Docker sont isolés pour chaque projet ; la matrice CI du gabarit couvre les 9 paires back et front, les 3 back seuls et les 3 fronts seuls ; elle tourne aussi chaque semaine et rejoue le test sur la version minimale de Copier ; la version minimale de Copier passe de 9.0.0 à 9.14.3, avec une note dans `MIGRATION.md`.
- Vérifié : le test du lot (`tests/unit/test-starter-engine.sh`) est vert, démarrage réel par Docker compris : trois scénarios de mise à jour sur deux passes, activation sur un projet qui a déjà son `Makefile` ou son `.gitignore`, compatibilité depuis v1.20.0, recherche de secrets et exécution locale des six étapes de la CI générée ; la suite complète du gabarit est verte (113 tests sur 113) et la non-régression rend `ok` à chaque ronde ; le volet réel démarre PostgreSQL et Keycloak avec la base de test et deux utilisateurs d'essai, et prouve que deux projets dans des dossiers de même nom ne partagent rien ; codex (gpt-6-astra, niveau élevé, revue croisée) a fait six revues adverses et six revues de complétude ; le nombre de défauts ouverts est passé de 4 à 1.
- Non vérifié : la CI GitHub n'a pas tourné, faute de facturation du compte : `starters-matrix.yml`, son job `copier-floor` et `app-ci.yml` sur un vrai dépôt ; aucune version de Copier antérieure à 9.14.3 n'a été testée ; `make dev` n'a pas été lancé de bout en bout avec des applications, car les socles de techno n'existent pas encore ; le profil de conformité est faux pour trois présentations inhabituelles du contrat YAML (défaut encore ouvert, voir « Raison »).
- Décisions à valider : décisions 16, 17, 18, 19, 20 et 21.
- Rondes de correction : 5.
- PR en brouillon, marquée « non abouti » : https://github.com/qhuy/ai_context/pull/26
- La raison : après six revues croisées, Codex signale encore un défaut mineur : la déduction du profil de conformité ne lit pas vraiment le YAML du contrat ; le nombre de défauts ouverts n'a pas baissé deux rondes de suite (1, 1 puis 1) : `aic.sh dev round` a classé le lot non abouti, et la PR est ouverte en brouillon.
- Ce qui est conservé : la branche poussée `aic/core-socles-techniques-03` (commits ce136dca et 12c121ff) et la PR en brouillon https://github.com/qhuy/ai_context/pull/26 ; la preuve « non abouti » `.docs/features/core/starter-engine/review/2026-11-26-b47cd3a6.md` et le worklog de la fiche, avec les six rondes, les constats, les corrections et les preuves.
- Pour relancer : corriger le défaut sur la branche `aic/core-socles-techniques-03`, dans une session ordinaire : lire `apps/api/openapi.yaml` avec un vrai analyseur YAML, ou exiger `CONFORMANCE_PROFILE` quand le contrat n'est pas écrit en blocs, et ajouter les trois contre-exemples au volet GEN-5 de `tests/unit/test-starter-engine.sh` ; puis soumettre de nouveau à Codex ; ou garder la PR #26 en l'état : écrire à une session ouverte avec l'option allumée « Le lot socles-techniques-03 du chantier 2026-11-26-socles-techniques est gardé tel quel, passe-le livré » ; il passe alors `delivered` avec ses décisions à valider, et les lots 04 à 11 peuvent partir.
- Fichier de lot : `socles-techniques-03.md`.

### Lot 4 — Lot 2 du cahier — contrat OpenAPI et suite de conformité — Non livré, à reprendre

- Vérifié : rien, le lot n'est pas livré.
- Non vérifié : tout le lot, qui n'est pas livré.
- La raison : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : Docker (fournisseur d'identité de développement et suite de conformité). Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter).
- Ce qui est conservé : rien : aucune branche ni copie de travail n'a été créée pour ce lot.
- Pour relancer : faire passer d'abord le lot 03 à l'état livré (voir les deux façons dans son fichier), puis les lots qui précèdent celui-ci dans la chaîne ; ensuite : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev base .docs/batches/2026-11-26-socles-techniques/socles-techniques-04.md`, puis suivre `.ai/workflows/dev-chantier.md`.
- Fichier de lot : `socles-techniques-04.md`.

### Lot 5 — Lot 3 du cahier — socle back Go — Non livré, à reprendre

- Vérifié : rien, le lot n'est pas livré.
- Non vérifié : tout le lot, qui n'est pas livré.
- La raison : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : Go et Docker. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter).
- Ce qui est conservé : rien : aucune branche ni copie de travail n'a été créée pour ce lot.
- Pour relancer : faire passer d'abord le lot 03 à l'état livré (voir les deux façons dans son fichier), puis les lots qui précèdent celui-ci dans la chaîne ; ensuite : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev base .docs/batches/2026-11-26-socles-techniques/socles-techniques-05.md`, puis suivre `.ai/workflows/dev-chantier.md`.
- Fichier de lot : `socles-techniques-05.md`.

### Lot 6 — Lot 4 du cahier — socle Expo — Non livré, à reprendre

- Vérifié : rien, le lot n'est pas livré.
- Non vérifié : tout le lot, qui n'est pas livré.
- La raison : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : Node (présent) et le socle back du lot 3. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter).
- Ce qui est conservé : rien : aucune branche ni copie de travail n'a été créée pour ce lot.
- Pour relancer : faire passer d'abord le lot 03 à l'état livré (voir les deux façons dans son fichier), puis les lots qui précèdent celui-ci dans la chaîne ; ensuite : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev base .docs/batches/2026-11-26-socles-techniques/socles-techniques-06.md`, puis suivre `.ai/workflows/dev-chantier.md`.
- Fichier de lot : `socles-techniques-06.md`.

### Lot 7 — Lot 5 du cahier — socle back .NET — Non livré, à reprendre

- Vérifié : rien, le lot n'est pas livré.
- Non vérifié : tout le lot, qui n'est pas livré.
- La raison : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : .NET (présent) et Docker. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter).
- Ce qui est conservé : rien : aucune branche ni copie de travail n'a été créée pour ce lot.
- Pour relancer : faire passer d'abord le lot 03 à l'état livré (voir les deux façons dans son fichier), puis les lots qui précèdent celui-ci dans la chaîne ; ensuite : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev base .docs/batches/2026-11-26-socles-techniques/socles-techniques-07.md`, puis suivre `.ai/workflows/dev-chantier.md`.
- Fichier de lot : `socles-techniques-07.md`.

### Lot 8 — Lot 6 du cahier — socle React/Next — Non livré, à reprendre

- Vérifié : rien, le lot n'est pas livré.
- Non vérifié : tout le lot, qui n'est pas livré.
- La raison : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : Node (présent) et le socle back du lot 3. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter).
- Ce qui est conservé : rien : aucune branche ni copie de travail n'a été créée pour ce lot.
- Pour relancer : faire passer d'abord le lot 03 à l'état livré (voir les deux façons dans son fichier), puis les lots qui précèdent celui-ci dans la chaîne ; ensuite : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev base .docs/batches/2026-11-26-socles-techniques/socles-techniques-08.md`, puis suivre `.ai/workflows/dev-chantier.md`.
- Fichier de lot : `socles-techniques-08.md`.

### Lot 9 — Lot 8 du cahier — socle back FastAPI — Non livré, à reprendre

- Vérifié : rien, le lot n'est pas livré.
- Non vérifié : tout le lot, qui n'est pas livré.
- La raison : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : uv et Docker. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter).
- Ce qui est conservé : rien : aucune branche ni copie de travail n'a été créée pour ce lot.
- Pour relancer : faire passer d'abord le lot 03 à l'état livré (voir les deux façons dans son fichier), puis les lots qui précèdent celui-ci dans la chaîne ; ensuite : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev base .docs/batches/2026-11-26-socles-techniques/socles-techniques-09.md`, puis suivre `.ai/workflows/dev-chantier.md`.
- Fichier de lot : `socles-techniques-09.md`.

### Lot 10 — Lot 10 du cahier — socle Flutter — Non livré, à reprendre

- Vérifié : rien, le lot n'est pas livré.
- Non vérifié : tout le lot, qui n'est pas livré.
- La raison : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : Flutter et Docker. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter).
- Ce qui est conservé : rien : aucune branche ni copie de travail n'a été créée pour ce lot.
- Pour relancer : faire passer d'abord le lot 03 à l'état livré (voir les deux façons dans son fichier), puis les lots qui précèdent celui-ci dans la chaîne ; ensuite : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev base .docs/batches/2026-11-26-socles-techniques/socles-techniques-10.md`, puis suivre `.ai/workflows/dev-chantier.md`.
- Fichier de lot : `socles-techniques-10.md`.

### Lot 11 — Lot 11 du cahier — preuves, traçabilité et documentation — Non livré, à reprendre

- Vérifié : rien, le lot n'est pas livré.
- Non vérifié : tout le lot, qui n'est pas livré.
- La raison : le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`) ; la cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots ; outils propres à ce lot : tous les outils des lots 3 à 10. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter).
- Ce qui est conservé : rien : aucune branche ni copie de travail n'a été créée pour ce lot.
- Pour relancer : faire passer d'abord le lot 03 à l'état livré (voir les deux façons dans son fichier), puis les lots qui précèdent celui-ci dans la chaîne ; ensuite : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev base .docs/batches/2026-11-26-socles-techniques/socles-techniques-11.md`, puis suivre `.ai/workflows/dev-chantier.md`.
- Fichier de lot : `socles-techniques-11.md`.

## Mots utilisés

- **Chantier** : l'ensemble des lots tirés d'une même fiche, développés à la suite par des agents, sans validation humaine entre eux.
- **Lot** : une part du chantier, développée sur sa propre branche et livrée par sa propre PR.
- **PR** (demande de fusion) : la proposition de fusionner une branche dans `claude/exciting-mayer-rfk4er`, que vous relisez, approuvez puis fusionnez chez l'hébergeur du dépôt.
- **Fiche** : le document qui décrit la fonctionnalité attendue, sous `.docs/features/` ; les agents ne font que ce qu'elle prévoit.
- **Branche de suivi**, **PR de suivi** : la branche `aic/batch-2026-11-26-socles-techniques` ne contient que les fichiers de lot et ce compte rendu, jamais de code ; sa PR se fusionne en dernier pour garder l'historique du chantier.
- **Fichier de lot** : le fichier du dossier `.docs/batches/2026-11-26-socles-techniques` qui garde l'état d'un lot, ce qui a été fait et pourquoi.
- **Décision prise sans vous** : un choix que l'agent a fait seul pendant le chantier, que vous acceptez ou refusez.
- **Revue**, **ronde de correction** : une revue est la relecture du code par un agent relecteur, la première porte le numéro 0 ; une ronde est une correction suivie d'une nouvelle revue.
- **Non abouti** : un lot dont les défauts relevés ne baissaient plus ; sa PR reste en brouillon.
- **Session d'agent** : un agent de développement ouvert dans le terminal, à qui l'on écrit en français. Pour l'ouvrir, tapez `claude` pour Claude Code, ou `codex` pour Codex.
- **Option du chantier autonome** : `AI_CONTEXT_DEV_UNATTENDED=1`, écrit devant la commande qui ouvre la session ; elle laisse l'agent travailler sans vous demander d'accord.
- **Poste**, **dossier de travail** : l'ordinateur et le dossier où un lot a été développé.
