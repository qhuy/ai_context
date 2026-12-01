// make remove-example: removes the example module notes (feature, routes,
// texts, tests, steps of the web scenario). The contract and the generated client are
// handled by the Makefile and the root (make gen-client).
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, rmSync, writeFileSync } from 'node:fs';

const BLOCK = /^[ \t]*(\/\/|\{\/\*) example:begin.*\n[\s\S]*?^[ \t]*(\/\/|\{\/\*) example:end.*\n/gm;
// Everything is read before anything is written or removed: a missing file stops
// the command and leaves the project as it was.
const edits = [
  'app/providers.tsx',
  'app/(app)/page.tsx',
  'lib/testing/render.tsx',
  'lib/i18n/i18n.test.ts',
  'e2e/web.spec.ts',
].map((file) => {
  const text = readFileSync(file, 'utf8');
  return { file, text, stripped: text.replace(BLOCK, '') };
});
for (const { file, text, stripped } of edits) {
  if (stripped === text) continue;
  writeFileSync(file, stripped);
  execFileSync('npx', ['prettier', '--write', '--log-level', 'warn', file], { stdio: 'inherit' });
}
rmSync('features/notes', { recursive: true, force: true });
rmSync('app/(app)/notes', { recursive: true, force: true });
// docs/security-baseline.md: the proofs taken from the example go; a row left
// without proof becomes the project's responsibility.
const baseline = '../../docs/security-baseline.md';
if (existsSync(baseline)) {
  const text = readFileSync(baseline, 'utf8');
  const mention = text.includes('à la charge du projet') ? 'à la charge du projet' : "project's responsibility";
  const lines = text.split('\n').map((line) => {
    if (!line.startsWith('| ') || !line.includes('apps/web/features/notes/')) return line;
    const cells = line.split(' | ');
    // Proofs are written between backquotes; a test title may hold commas.
    const kept = (cells[cells.length - 1].match(/`[^`]+`/g) ?? []).filter(
      (proof) => !proof.includes('apps/web/features/notes/'),
    );
    cells[cells.length - 1] = `${kept.join(', ') || mention} |`;
    return cells.join(' | ');
  });
  writeFileSync(baseline, lines.join('\n'));
  console.log('remove-example: proofs of the example removed from docs/security-baseline.md');
}
console.log('remove-example: notes removed from apps/web (feature, routes, texts, tests, web scenario)');
