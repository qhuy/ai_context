#!/bin/bash
# Contrat écrit du workflow aic-dev allégé : nominal dans dev.md, cas conditionnels
# dans dev-annexe.md, exécution répétitive dans trois scripts testés séparément.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
dev="$source_root/.ai/workflows/dev.md"
annexe="$source_root/.ai/workflows/dev-annexe.md"
jinja="$source_root/template/.ai/workflows/dev.md.jinja"
annexe_jinja="$source_root/template/.ai/workflows/dev-annexe.md.jinja"
probe="$source_root/.ai/scripts/aic-dev-probe.sh"
loop="$source_root/.ai/scripts/aic-dev-debate-loop.sh"
exporter="$source_root/.ai/scripts/aic-dev-export-evidence.sh"
fails=0

contains() {
  local label="$1" needle="$2" file="$3"
  if grep -qF -- "$needle" "$file"; then echo "  ✓ $label"; else
    echo "  ✗ $label (absent : $needle dans $file)"; fails=$((fails + 1))
  fi
}
lacks() {
  local label="$1" needle="$2" file="$3"
  if grep -qF -- "$needle" "$file"; then
    echo "  ✗ $label (présent : $needle)"; fails=$((fails + 1))
  else echo "  ✓ $label"; fi
}

for file in "$dev" "$annexe" "$jinja" "$annexe_jinja" "$probe" "$loop" "$exporter"; do
  [[ -f "$file" ]] || { echo "  ✗ fichier absent : $file"; exit 1; }
done

echo "[1/9] parcours nominal borné et routage conditionnel"
lines="$(wc -l < "$dev" | tr -d ' ')"
if [[ "$lines" -lt 200 ]]; then echo "  ✓ dev.md sous 200 lignes ($lines)"; else echo "  ✗ dev.md trop long ($lines)"; fails=$((fails + 1)); fi
contains "pointeur annexe" "Charger [l'annexe](dev-annexe.md) seulement" "$dev"
contains "reprise routée" "--resume <scope/id>" "$dev"
contains "débat risqué routé" "charger « Débat risqué » dans l'annexe" "$dev"
contains "cas D routé" "Charger « Cas D » dans l'annexe" "$dev"

echo "[2/9] décisions 13 à 15"
contains "suite complète planifiée sur la base" "check-baseline-regression.sh --plan --base=origin/<base>" "$dev"
contains "code unknown jamais documentaire" "unknown\` ne vaut jamais documentaire" "$dev"
contains "tests issus du comportement" "chaque comportement de \`Comportement attendu\`" "$dev"
contains "rouge conservé" '$TMP/derived-tests-red.txt' "$dev"
contains "six familles de conventions" 'back.md`, `front.md`, `architecture.md`, `security.md`, `tech-*.md`, `stack-*.md' "$dev"
contains "mêmes conventions pour les trois rôles" "producteur, le reviewer et le juge liront ces mêmes fichiers" "$dev"

echo "[3/9] décisions 16 et 17"
contains "plafond par discussion" '| `debate.max_iterations` |' "$dev"
contains "boucle extraite" "aic-dev-debate-loop.sh" "$dev"
contains "tour unitaire" 'run "$discussion" --next "$next" --max-turns 1' "$loop"
contains "arrêt au renvoi" 'renvoi=1' "$loop"
contains "dépôt dans la même discussion" 'add-context "$DID" --context-file' "$annexe"
contains "dépendance non prévue" "dépendance/paquet non prévu" "$annexe"
contains "seconde correction" "seconde correction" "$annexe"
# Option de chantier autonome (workflow/aic-dev-chantier-autonome, lot 5) : la ronde unique reste la
# règle option éteinte ; option active, boucle sans plafond et sortie « non abouti ».
contains "ronde unique, option éteinte" "Une seule ronde par run" "$annexe"
contains "boucle option active" 'la ronde unique devient une boucle sans plafond' "$annexe"
contains "décision de boucle" 'aic.sh dev round <fichier-de-lot>' "$annexe"
contains "non abouti en brouillon" 'livrer avec `AIC_PR_DRAFT=1`' "$annexe"
contains "option éteinte inchangée" "Option éteinte, rien ne change." "$annexe"
contains "renvoi depuis dev.md" 'deviennent la boucle sans plafond de `dev-annexe.md`' "$dev"
contains "exception de la revue applicative" 'boucle sans plafond et sortie « non abouti »' "$source_root/.ai/review/application-review.md"

echo "[4/9] scripts extraits et contrats d'erreur"
contains "sonde probe-only" "run 0000 --probe-only --allow-real-agents" "$probe"
contains "sonde directe sans cockpit" "probe_agent_cli" "$probe"
contains "un agent autorise le run" "rend 0 dès qu'un candidat répond" "$dev"
contains "aucun agent est le seul arrêt de disponibilité" "aucun agent n'est disponible : cas D" "$dev"
contains "cockpit optionnel pour risky" "L'absence de cockpit ne bloque aucun niveau" "$dev"
contains "risky sans cockpit en adverse" "Sans cockpit exécutable, lancer la revue adverse" "$dev"
contains "cockpit validé seulement au débat choisi" "seulement si le chemin débat est effectivement choisi" "$dev"
contains "cockpit invalide replie vers adverse" 'utiliser la revue adverse `risky`' "$dev"
contains "modèle choisi par niveau" 'debate.review_standard' "$dev"
contains "refus précédent annoncé" "cause des refus précédents" "$dev"
contains "preuve non croisée" "review_note: revue non croisée" "$dev"
contains "triple auteur séparé" '--author-model=<modèle-auteur> --author-effort=<effort-auteur>' "$dev"
contains "aucun modèle croisé" "ne jamais croiser les options entre fournisseurs" "$dev"
contains "anciennes clés refusées dès la précondition" "code 40 dès cette précondition" "$dev"
contains "aucun modèle par défaut au repli" "jamais un appel adverse avec un modèle par défaut" "$dev"
contains "repli auteur sans modèle qualifié arrêté" "fallback reason=modele-auteur-absent" "$dev"
contains "export avec l'empreinte réelle" '--fingerprint="$FP"' "$dev"
contains "repli après indisponibilité" "perte d’un fournisseur après un débat" "$annexe"
lacks "ancienne dépendance à deux sondes" "deux sondes vertes" "$dev"
contains "status JSON après tour" 'status "$discussion" --json' "$loop"
contains "issue illisible en erreur" "outcome-illisible" "$loop"
contains "progression par compteur" 'after_iteration' "$loop"
contains "progression par dernier tour" 'after_turn' "$loop"
contains "double marqueur documenté" '`iteration` augmente **et** si `last_turn_id` change' "$annexe"
contains "code run ne tranche pas" 'même si `run` rend un code non nul' "$annexe"
contains "consensus limité au débat lancé" "seulement si un débat a réellement été lancé" "$dev"
contains "risky adverse go sort sans status" 'sans lire de statut ni exiger `consensus_auto`' "$dev"
contains "preuve risky adverse exportée seule" "exporter la preuve seule, sans discussion" "$dev"
contains "table trace discussion seulement après débat" "discussion complète seulement après débat" "$annexe"
contains "ronde risky adverse sans discussion" 'ne crée ni discussion ni `add-context`' "$annexe"
contains "empreinte risky recalculée séparément" 'recalculer `FP` par `delta-fingerprint.sh --staged`' "$annexe"
contains "niveau risky jamais abaissé" 'review-level.sh --staged --min-level=risky' "$annexe"
contains "ancienne discussion conditionnée" "Si le chemin initial était un débat" "$annexe"
contains "export scanne avant copie" 'scan "$proof"' "$exporter"
contains "export indexe la preuve" 'git add -- "$proof_dest"' "$exporter"
contains "discussion facultative mais couplée" "discussion et discussion-id doivent être fournis ensemble" "$exporter"

echo "[5/9] règles rares et reprise"
contains "ronde de preuve unique" "relancer une seule fois la boucle" "$annexe"
contains "pending avant dépôt" "pending_fingerprint" "$annexe"
contains "aucun tour avant dépôt" "Seulement après \`CONTEXT:" "$annexe"
contains "agent unique en contexte neuf" "un seul déclenche une revue adverse neuve" "$annexe"
contains "FIRST_PREV restauré" "FIRST_PREV=.outcome" "$annexe"
contains "aucun délai ne tranche" "aucun délai ne tranche" "$annexe"
contains "liste D fermée" "Liste fermée" "$annexe"
contains "issue consensus réservée au débat" 'pour un débat, issue autre que `consensus_auto`' "$annexe"

echo "[6/9] table durable des règles déplacées"
contains "table présente" "## Table de conservation et de déplacement des règles" "$annexe"
rows="$(awk '/^## Table de conservation/{on=1;next} on && /^\|/{n++} END{print n+0}' "$annexe")"
if [[ "$rows" -ge 75 ]]; then echo "  ✓ au moins 75 lignes de traçabilité ($rows)"; else echo "  ✗ table trop courte ($rows)"; fails=$((fails + 1)); fi
for target in aic-dev-probe.sh aic-dev-debate-loop.sh aic-dev-export-evidence.sh 'annexe « Reprise »' 'annexe « Cas D »'; do
  contains "destination tracée : $target" "$target" "$annexe"
done

echo "[7/9] exception de réutilisation de non-régression"
reuse="Exception « fiches ignorées »"
contains "workflow nominal" "$reuse" "$dev"
for file in "$dev" "$jinja"; do
  contains "PR : titre des co-propriétaires" 'Fiches co-propriétaires non tracées, à confirmer' "$file"
  contains "PR : reprise des lignes stables" 'CO-OWNER-UNTRACED:' "$file"
  contains "PR : aucune rubrique vide" 'Si aucune ligne' "$file"
done
for ship in .claude/skills/aic-ship/workflow.md .agents/skills/aic-ship/workflow.md \
            template/.claude/skills/aic-ship/workflow.md.jinja template/.agents/skills/aic-ship/workflow.md.jinja; do
  contains "aic-ship $ship" "$reuse" "$source_root/$ship"
  contains "ship : titre des co-propriétaires $ship" 'Fiches co-propriétaires non tracées, à confirmer' "$source_root/$ship"
  contains "ship : lignes stables $ship" 'CO-OWNER-UNTRACED:' "$source_root/$ship"
  contains "ship : aucune rubrique vide $ship" 'Si aucune ligne' "$source_root/$ship"
done
contains "aide check-baseline" "$reuse" "$source_root/.ai/scripts/check-baseline-regression.sh"

echo "[8/9] miroirs"
if diff <(sed 's/{{ docs_root }}/.docs/g' "$jinja") "$dev" >/dev/null; then echo "  ✓ dev miroir"; else echo "  ✗ dev miroir"; fails=$((fails + 1)); fi
if cmp -s "$annexe" "$annexe_jinja"; then echo "  ✓ annexe miroir"; else echo "  ✗ annexe miroir"; fails=$((fails + 1)); fi
for name in aic-dev-probe.sh aic-dev-debate-loop.sh aic-dev-export-evidence.sh; do
  if cmp -s "$source_root/.ai/scripts/$name" "$source_root/template/.ai/scripts/$name.jinja"; then echo "  ✓ miroir $name"; else echo "  ✗ miroir $name"; fails=$((fails + 1)); fi
done
lacks "ancien bloc de boucle absent du workflow" 'NEXT="${FIRST_AGENT:-$AUTHOR}"' "$dev"

echo "[9/9] option de chantier autonome : trancher ou mettre de côté (lot 6)"
chantier="$source_root/.ai/workflows/dev-chantier.md"
[[ -f "$chantier" ]] || { echo "  ✗ fichier absent : $chantier"; exit 1; }
if cmp -s "$chantier" "$source_root/template/.ai/workflows/dev-chantier.md.jinja"; then echo "  ✓ dev-chantier miroir"; else echo "  ✗ dev-chantier miroir"; fails=$((fails + 1)); fi
contains "renvoi depuis dev.md" 'charger aussi [dev-chantier.md](dev-chantier.md)' "$dev"
contains "classement à la place des cas D" "Il remplace, option active, la liste fermée de l'annexe" "$chantier"
rows="$(awk '/^## Classement des situations/{on=1;next} /^## /{on=0} on && /^\| [^-]/{n++} END{print n-1}' "$chantier")"
if [[ "$rows" -eq 19 ]]; then echo "  ✓ dix-neuf situations classées"; else echo "  ✗ situations classées : $rows au lieu de 19"; fails=$((fails + 1)); fi
contains "situation non nommée : blocage" "Une situation que le classement ne nomme pas est un blocage." "$chantier"
contains "décision en six lignes" "en six lignes : question, choix, raison, option écartée, coût d'un refus, où le voir" "$chantier"
# Recette du lot 8 : deux lots qui changent d'état au même moment arrivent tous deux sur la branche de suivi.
contains "état commité et poussé sans forcer" "puis poussé sans forcer : deux lots qui changent d'état au même moment sont inscrits l'un après l'autre" "$chantier"
contains "push refusé : rebase, jamais --force" 'se règle par `git fetch origin` et `git rebase origin/aic/batch-<chantier>` puis un nouveau push ; un conflit est un blocage' "$chantier"
contains "relance par l'opérateur : commit local hors du dossier jamais poussé" "Un commit local non poussé n'est jamais poussé tel quel" "$chantier"
contains "relance par l'opérateur : renommage extérieur vu" '`git diff --no-renames --name-only origin/aic/batch-<chantier> HEAD`' "$chantier"
contains "annexe : cas D remplacés option active" "cette liste fermée et cet arrêt sont remplacés par le classement" "$annexe"
contains "annexe : cas D inchangés option éteinte" "Option éteinte, rien ne change." "$annexe"
contains "base : jamais un lot non abouti" "Un lot non abouti (PR en brouillon) ne sert jamais de base." "$chantier"
contains "base : commande" 'aic.sh dev base <fichier-de-lot>' "$chantier"
contains "lot complémentaire : règle" "Un seul lot complémentaire par besoin, une seule relance du lot qui l'a demandé, aucun plafond global" "$chantier"
contains "lot complémentaire : attente avec poste et dossier" 'passe le demandeur à `waiting` avec `host`' "$chantier"
contains "relance : reprise ou départ de zéro" 'aic.sh dev relaunch <fichier-de-lot>' "$chantier"
# Règle 7 du compte rendu : la relance demandée par l'opérateur après la fin du chantier.
contains "relance par l'opérateur : phrase exacte" "« Relance le lot <lot> du chantier <chantier> »" "$chantier"
contains "relance par l'opérateur : branche de suivi à jour, sans réinitialisation" 'jamais `-B` ni `reset`. Puis `git merge --ff-only origin/aic/batch-<chantier>`' "$chantier"
contains "relance par l'opérateur : fiche complétée reçue par la base" "sa branche de départ reçoit la branche d'intégration à jour" "$chantier"
contains "fin du chantier : mise à jour sans suivi configuré" 'puis `git merge --ff-only origin/aic/batch-<chantier>` la met à jour' "$chantier"
contains "relance par l'opérateur : lot non abouti gardé, inscrit livré" "issue \`decisions-to-validate\` s'il garde des décisions, sinon \`to-review\`" "$chantier"
contains "relance par l'opérateur : lot non parti" '`BASE: not-started` laisse le lot tel quel' "$chantier"
contains "relance par l'opérateur : lot livré hors de l'option" "un lot livré ou non abouti se corrige hors de l'option" "$chantier"
contains "relance par l'opérateur : compte rendu refait" '`aic.sh dev report` puis `aic.sh dev finish`' "$chantier"
contains "corps d'un lot : fiche à compléter" '| `## Fiche à compléter` |' "$chantier"
contains "compte rendu : règle 7" "Règle 7 : chaque action donne un geste précis" "$chantier"
contains "dev-plan : adresse de la PR de suivi inscrite" 'inscrit son adresse (`tracking_pr`) dans chaque fichier de lot' "$source_root/.ai/workflows/dev-plan.md"
contains "annexe : reprise sans réponse humaine option active" "aucune réponse humaine n'est exigée" "$annexe"
contains "débat sans accord : nouveau débat qui cite l'ancien" "Sa question cite l'ancien" "$chantier"
contains "débat : aucune réponse à la place d'un humain" 'pas de `ai-debate arbitrate`' "$chantier"
contains "annexe : arbitrate jamais appelé" "\`arbitrate\` inscrit un arbitrage humain et n'est jamais appelé" "$annexe"
contains "débat en échec technique : blocage" '--blocked=<raison>` ; blocage, aucune réponse dans l'"'"'outil' "$chantier"
contains "ouverture de PR en échec : blocage" "Une ouverture de PR qui échoue après le push est un blocage" "$chantier"
contains "contrôles conservés" "Aucun contrôle par script ou par hook n'est désactivé" "$chantier"
contains "espace du lot : destruction libre dedans, blocage ailleurs" "Hors de cet espace, une telle action indispensable est un blocage." "$chantier"
contains "dev-plan : passage de relais" "l'ordre des lots remplace cette confirmation" "$source_root/.ai/workflows/dev-plan.md"
contains "subagent : go du coordinateur" '`go` du coordinateur est le lancement du chantier' "$source_root/.ai/workflows/subagent-lots.md"
contains "subagent : cross-scope" "des lots ou un lot complémentaire remplace la confirmation" "$source_root/.ai/workflows/subagent-contract.md"
contains "subagent : retour de lot, parcours débat" '`ADVERSE_REVIEW:` seulement pour le parcours revue adverse ; pour le parcours' "$source_root/.ai/workflows/subagent-lots.md"
contains "subagent : preuve du parcours débat" 'débat, la preuve équivalente est l'"'"'issue `consensus_auto` du débat' "$source_root/.ai/workflows/subagent-lots.md"
contains "subagent : retour de lot, parcours revue adverse" '`REVIEW_EVIDENCE:` dans les deux parcours (`.ai/scripts/check-review-evidence.sh`) ;' "$source_root/.ai/workflows/subagent-lots.md"
contains "subagent : preuve manquante, à continuer" "sans la preuve de son parcours est 🔁 à continuer" "$source_root/.ai/workflows/subagent-lots.md"
for sc in "$source_root/.ai/workflows/subagent-lots.md" "$source_root/template/.ai/workflows/subagent-lots.md.jinja"; do
  contains "relais complet : règle" "Le coordinateur relaie en entier." "$sc"
  contains "relais complet : message entier" "jamais le seul extrait de la note" "$sc"
  contains "relais complet : demandes mot pour mot" "chaque demande qu'elle pose, mot pour mot" "$sc"
  contains "relais complet : avis distinct" "puis son propre avis, en disant qu'il relaie" "$sc"
  contains "relais complet : réponse citée" "l'utilisateur à la session lancée en citant ses mots" "$sc"
done
lacks "subagent : plus de seuil réputé franchi" "le seuil a été franchi au 38ᵉ appel" "$source_root/.ai/workflows/subagent-lots.md"
contains "initiative : section de l'option" "## Option de chantier autonome" "$source_root/.ai/agent/initiative-contract.md"
for ship in .claude/skills/aic-ship/workflow.md .agents/skills/aic-ship/workflow.md \
            template/.claude/skills/aic-ship/workflow.md.jinja template/.agents/skills/aic-ship/workflow.md.jinja; do
  contains "aic-ship : exception du chantier $ship" 'le lancement du chantier (`.ai/workflows/dev-chantier.md`)' "$source_root/$ship"
done
# La procédure de l'option ne renvoie vers aucune commande que la chaîne n'appelle pas (famille
# F11 de l'inventaire) : ni dans dev-chantier.md, ni dans les paragraphes de l'option ailleurs.
option_text="$(cat "$chantier"; for f in "$dev" "$annexe" "$source_root/.ai/workflows/dev-plan.md" "$source_root/.ai/workflows/subagent-contract.md" "$source_root/.ai/workflows/subagent-lots.md" "$source_root/.ai/agent/initiative-contract.md"; do
  awk '/^## Option de chantier autonome/{sec=1; print; next} sec && /^## /{sec=0} sec{print; next}
       /Option de chantier autonome/{on=1} on{print} on && /^$/{on=0}' "$f"; done)"
for cmd in 'aic undo' 'aic done' 'aic-onboard' 'project-overlay-sync' 'project-guardrails' 'feature-audit' \
           'feature-resume' 'feature-done' 'aic-diagnose' 'aic-status' 'document-feature' 'aic-undo'; do
  if grep -qiF -- "$cmd" <<< "$option_text"; then echo "  ✗ procédure de l'option : renvoi vers $cmd"; fails=$((fails + 1))
  else echo "  ✓ procédure de l'option : aucun renvoi vers $cmd"; fi
done

if [[ "$fails" -ne 0 ]]; then echo "FAIL: $fails contrat(s) aic-dev"; exit 1; fi
echo "PASS: workflow aic-dev allégé"
