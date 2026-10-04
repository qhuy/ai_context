# Revue croisée Codex — passe 2 — 2026-10-04 (gpt-6-astra, lecture seule)

VERDICT: blocked — un secret présent dans une ligne inchangée du diff peut encore être transmis au cockpit.

État des six constats précédents :

1. **FERMÉ** — Le cas D conserve le travail localement, sans commit, push ni PR : `.ai/workflows/dev.md:201`.
2. **FERMÉ** — La reprise exige `HEAD = BASE_SHA`, puis réindexe le changement complet : `.ai/workflows/dev.md:218`.
3. **FERMÉ** — La décision doit être copiée sans réécriture ; une contradiction impose un cas D : `.ai/workflows/dev.md:164`.
4. **FERMÉ** pour le secret **supprimé** — Le filtre couvre maintenant les lignes `-` et `+` : `.ai/workflows/dev.md:101`. Vérification avec une valeur factice : suppression détectée, code 0.
5. **FERMÉ** — Le dépassement de 120 000 octets impose un cas D, sans résumé de repli : `.ai/workflows/dev.md:97`.
6. **FERMÉ** — Une valeur explicitement vide produit bien l’option vide : `.ai/workflows/dev.md:34`. Le cockpit désactive alors son repli sur l’environnement : `/Users/huy/Documents/Perso/ai_debate/lib/ai_debate/cli.py:58`.

**Nouveau constat — Sévérité : élevée. Le contrôle laisse passer les secrets des lignes de contexte.**

- **Preuve :** `.ai/workflows/dev.md:94` impose de joindre le diff complet. Le filtre de la ligne 101 ne conserve que les lignes commençant par `+` ou `-`, puis la ligne 104 demande de réutiliser le même contrôle sur les fichiers transmis. `tests/unit/test-debate-config.sh:267` attend explicitement qu’une ligne inchangée contenant `password: hunter2` soit ignorée. Le cockpit conserve ce contenu ; sa neutralisation traite la structure Markdown, sans masquer les secrets (`/Users/huy/Documents/Perso/ai_debate/lib/ai_debate/creation.py:368` et `:497`).
- **Impact :** modifier une ligne voisine d’un secret préexistant suffit à joindre ce secret au débat, malgré un contrôle déclaré négatif.
- **Correction attendue :** contrôler intégralement les fichiers finaux `question.md` et `context.md`, sans filtre sur les préfixes du diff ; toute correspondance impose un cas D avant `new`.
- **Validation :** reproduction en lecture seule avec une valeur factice : ligne supprimée détectée, code 0 ; ligne inchangée et sortie de gate ignorées, code 1. Ajouter ces deux cas aux tests et vérifier qu’ils empêchent la création de la discussion.