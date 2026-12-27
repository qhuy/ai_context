// Provenance of ui/primitives (run by `make lint`): each component is the one of
// react-native-reusables at the revision of scripts/reusables.json, plus the
// adaptations listed there, and nothing else. Undoing the adaptations and formatting
// must give the recorded hash of the upstream file.
//
//   node scripts/check-reusables.mjs             check ui/primitives
//   node scripts/check-reusables.mjs --upstream  check the recorded hashes against the
//                                                upstream revision (network)
//   node scripts/check-reusables.mjs --add <name>  add a component at the recorded
//                                                revision, then record it (network)
//   node scripts/check-reusables.mjs --record    record the current state, after adding
//                                                or editing a component (network)
import { createHash } from 'node:crypto';
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import prettier from 'prettier';

const manifestPath = 'scripts/reusables.json';
const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
const options = { ...JSON.parse(readFileSync('.prettierrc.json', 'utf8')), parser: 'typescript' };
const hash = async (text) =>
  createHash('sha256')
    .update(await prettier.format(text, options))
    .digest('hex');
const [mode, added] = process.argv.slice(2);
if (mode === '--add') {
  if (!/^[a-z-]+$/.test(added ?? '') || manifest.components[added]) {
    console.error(`check-reusables: --add takes the name of a component not added yet (got ${added})`);
    process.exit(1);
  }
  writeFileSync(`ui/primitives/${added}.tsx`, await prettier.format(await upstream(added), options), { flag: 'wx' });
  manifest.components[added] = { sha256: '' };
}
const names = readdirSync('ui/primitives')
  .filter((file) => file.endsWith('.tsx') && !file.endsWith('.test.tsx'))
  .map((file) => file.replace('.tsx', ''));

async function upstream(name) {
  const url = `https://raw.githubusercontent.com/${manifest.repository}/${manifest.revision}/${manifest.path}/${name}.tsx`;
  let response = await fetch(url);
  // A 5xx answer of GitHub is passing: two more tries, 2 then 4 seconds later.
  for (let wait = 2000; response.status >= 500 && wait <= 4000; wait *= 2) {
    await new Promise((resolve) => setTimeout(resolve, wait));
    response = await fetch(url);
  }
  if (!response.ok) throw new Error(`${url}: ${response.status}`);
  return (await response.text())
    .replaceAll('@/registry/nativewind/components/ui/', '@/ui/primitives/')
    .replaceAll('@/registry/nativewind/lib/utils', '@/ui/primitives/utils');
}

const record = mode === '--record' || mode === '--add';
const errors = [];
for (const name of names) {
  if (record) manifest.components[name] ??= { sha256: '' };
  const entry = manifest.components[name];
  if (!entry) {
    errors.push(`${name}: not in ${manifestPath}`);
    continue;
  }
  if (record || mode === '--upstream') {
    const expected = await hash(await upstream(name));
    if (record) entry.sha256 = expected;
    else if (expected !== entry.sha256) errors.push(`${name}: recorded hash is not the one of the upstream revision`);
  }
  let text = readFileSync(`ui/primitives/${name}.tsx`, 'utf8');
  for (const { upstream: from, project: to } of entry.adaptations ?? []) {
    if (text.split(to).length !== 2) errors.push(`${name}: adaptation not found once: ${to}`);
    text = text.replace(to, () => from);
  }
  if ((await hash(text)) !== entry.sha256) errors.push(`${name}: differs from upstream beyond its listed adaptations`);
}
for (const name of Object.keys(manifest.components))
  if (!names.includes(name)) errors.push(`${name}: listed but absent`);
if (errors.length) {
  console.error(`check-reusables: ${errors.length} error(s)\n${errors.map((error) => `  ${error}`).join('\n')}`);
  process.exit(1);
}
if (record) writeFileSync(manifestPath, `${JSON.stringify(manifest, null, 2)}\n`);
if (mode === '--add') {
  const { dependencies } = JSON.parse(readFileSync('package.json', 'utf8'));
  const used = [
    ...readFileSync(`ui/primitives/${added}.tsx`, 'utf8').matchAll(/from '(@rn-primitives\/[a-z-]+)'/g),
  ].map((m) => m[1]);
  const missing = used.filter((name) => !dependencies[name]);
  // The component compiles only with its dependencies: installed at an exact version, then make lint.
  if (missing.length)
    console.log(`check-reusables: install first: npm install --save-exact ${missing.join(' ')}, then make lint`);
}
console.log(`check-reusables: ${names.length} components of ${manifest.repository}@${manifest.revision.slice(0, 12)}`);
