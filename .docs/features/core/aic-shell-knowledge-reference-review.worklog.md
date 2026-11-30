
## 2026-11-30 — HANDOFF workflow → core : section « Copies remplacées » hors empreinte
- Traversée par `workflow/knowledge-rule-copy-campaign` (revue `2026-11-30-code-tranche`, constat B2 ; décision utilisateur « le code tranche », accord pour corriger les constats) : `KNOWLEDGE_FINGERPRINT_AWK` de `.ai/scripts/_knowledge-review.sh` (et miroir) saute aussi la section `## Copies remplacées`, trace des copies que le code contredisait, comme `## Incohérences ouvertes` : l'ajouter ne périme pas les rapports de vérification. Le lecteur des incohérences ouvertes est inchangé : ces lignes n'y sont pas comptées.
- Preuve : `tests/unit/test-knowledge-copy-campaign.sh` (empreinte inchangée après la trace ; échec vérifié sans l'exclusion).
