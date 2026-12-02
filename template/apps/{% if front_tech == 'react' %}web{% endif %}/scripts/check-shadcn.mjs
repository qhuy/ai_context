// Provenance of ui/primitives (run by `make lint`): each component is what the
// shadcn CLI pinned in package.json writes (style and aliases of components.json),
// plus the adaptations listed in scripts/shadcn.json, and nothing else. Undoing the
// adaptations and formatting must give the recorded hash of the CLI output. The
// registry of shadcn/ui is not versioned: the hashes recorded on the date of
// scripts/shadcn.json are the reference, and --upstream says whether it moved.
//
//   node scripts/check-shadcn.mjs               check ui/primitives (offline)
//   node scripts/check-shadcn.mjs --upstream    compare the recorded hashes with what
//                                               the CLI writes today (network)
//   node scripts/check-shadcn.mjs --add <name>  add a component with the CLI, record
//                                               it, and print its new dependencies (network)
//   node scripts/check-shadcn.mjs --record      record what the CLI writes for every
//                                               component, after an upgrade (network)
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import prettier from 'prettier';

const manifestPath = 'scripts/shadcn.json';
const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
const options = { ...JSON.parse(readFileSync('.prettierrc.json', 'utf8')), parser: 'typescript' };
const hash = async (text) =>
  createHash('sha256')
    .update(await prettier.format(text, options))
    .digest('hex');
const [mode, ...added] = process.argv.slice(2);
const pkg = JSON.parse(readFileSync('package.json', 'utf8'));
const cli = pkg.dependencies?.shadcn ?? pkg.devDependencies?.shadcn;
if (cli !== manifest.cli) {
  console.error(`check-shadcn: package.json pins shadcn ${cli}, ${manifestPath} was recorded with ${manifest.cli}`);
  process.exit(1);
}

// What the pinned CLI writes for these components, in a folder of its own: the
// project itself is left as it is, package.json and package-lock.json included.
function cliOutput(names) {
  const dir = mkdtempSync(join(tmpdir(), 'shadcn-'));
  const files = ['package.json', 'package-lock.json'].map((file) => [file, readFileSync(file, 'utf8')]);
  try {
    execFileSync('npx', ['--no-install', 'shadcn', 'add', ...names, '--yes', '--overwrite', '--path', dir], {
      stdio: ['ignore', 'pipe', 'inherit'],
    });
    const after = JSON.parse(readFileSync('package.json', 'utf8'));
    const before = JSON.parse(files[0][1]);
    const dependencies = Object.entries(after.dependencies ?? {})
      .filter(([name]) => !(before.dependencies ?? {})[name] && !(before.devDependencies ?? {})[name])
      .map(([name, range]) => `${name}@${range.replace(/^[\^~]/, '')}`);
    const texts = Object.fromEntries(
      readdirSync(dir).map((file) => [file.replace(/\.tsx$/, ''), readFileSync(join(dir, file), 'utf8')]),
    );
    return { dependencies, read: (name) => texts[name] ?? '' };
  } finally {
    // The CLI installs what a component needs with a version range: undone here,
    // the dependencies are installed at an exact version by hand (D13).
    for (const [file, text] of files) writeFileSync(file, text);
    rmSync(dir, { recursive: true, force: true });
  }
}

const names = () =>
  readdirSync('ui/primitives')
    .filter((file) => file.endsWith('.tsx') && !file.endsWith('.test.tsx'))
    .map((file) => file.replace('.tsx', ''));

const errors = [];
let upstream = null;
if (mode === '--add') {
  const fresh = added.filter((name) => /^[a-z-]+$/.test(name) && !manifest.components[name]);
  if (!fresh.length || fresh.length !== added.length) {
    console.error(`check-shadcn: --add takes names of components not added yet (got ${added.join(' ') || 'none'})`);
    process.exit(1);
  }
  upstream = cliOutput(fresh);
  for (const name of fresh) {
    writeFileSync(`ui/primitives/${name}.tsx`, await prettier.format(upstream.read(name), options), { flag: 'wx' });
    manifest.components[name] = { sha256: '' };
  }
  // Packages the CLI installed and package.json no longer lists go away again.
  if (upstream.dependencies.length) execFileSync('npm', ['prune', '--no-audit', '--no-fund'], { stdio: 'ignore' });
} else if (mode === '--upstream' || mode === '--record') {
  upstream = cliOutput(names());
}

const record = mode === '--record' || mode === '--add';
for (const name of names()) {
  const entry = manifest.components[name];
  if (!entry) {
    errors.push(`${name}: not in ${manifestPath}`);
    continue;
  }
  if (upstream && (mode !== '--add' || added.includes(name))) {
    const expected = await hash(upstream.read(name));
    if (record) entry.sha256 = expected;
    else if (expected !== entry.sha256)
      errors.push(`${name}: the CLI writes another component today than the recorded one`);
  }
  let text = readFileSync(`ui/primitives/${name}.tsx`, 'utf8');
  for (const { upstream: from, project: to } of entry.adaptations ?? []) {
    if (text.split(to).length !== 2) errors.push(`${name}: adaptation not found once: ${to}`);
    text = text.replace(to, () => from);
  }
  if ((await hash(text)) !== entry.sha256)
    errors.push(`${name}: differs from the shadcn CLI output beyond its listed adaptations`);
}
for (const name of Object.keys(manifest.components))
  if (!names().includes(name)) errors.push(`${name}: listed but absent`);
if (errors.length) {
  console.error(`check-shadcn: ${errors.length} error(s)\n${errors.map((error) => `  ${error}`).join('\n')}`);
  process.exit(1);
}
if (record) writeFileSync(manifestPath, `${JSON.stringify(manifest, null, 2)}\n`);
if (mode === '--add' && upstream.dependencies.length) {
  // The component compiles only with its dependencies: installed at an exact version, then make lint.
  console.log(
    `check-shadcn: install first: npm install --save-exact ${upstream.dependencies.join(' ')}, then make lint`,
  );
}
console.log(
  `check-shadcn: ${names().length} components of shadcn ${manifest.cli} (${manifest.style}, recorded ${manifest.recorded})`,
);
