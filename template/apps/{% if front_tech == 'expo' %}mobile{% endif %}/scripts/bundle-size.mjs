// Size of the exported bundles (PRF-4), per platform, compared with the reference
// of scripts/bundle-reference.json: more than +20 % fails the build. Also checks
// that the web loads screens on demand (one chunk per route) and prints the
// fingerprint of the export (MNT-2: two builds give the same one, every byte of
// every file counts, Hermes bytecode included). <dist> holds
// one export per platform (<dist>/web, <dist>/ios, <dist>/android): exporting
// them in one run gave different modules from one run to the next (observed with
// Expo SDK 58, cause not established); one export per platform does not.
//
//   node scripts/bundle-size.mjs <dist>                    check against the reference
//   node scripts/bundle-size.mjs <dist> --write-reference  record the current sizes
//   node scripts/bundle-size.mjs <dist> --fingerprint      print the fingerprint only
import { createHash } from 'node:crypto';
import { readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { basename, join, relative } from 'node:path';

const [dist = 'dist', mode] = process.argv.slice(2);
const referencePath = new URL('./bundle-reference.json', import.meta.url);
const MAX_GROWTH = 0.2;

function walk(dir) {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? walk(path) : [path];
  });
}

const files = walk(dist).sort();
if (mode === '--fingerprint') {
  const hash = createHash('sha256');
  for (const f of files) {
    hash.update(`${relative(dist, f)}\0`).update(readFileSync(f));
  }
  console.log(`sha256:${hash.digest('hex')}`);
  process.exit(0);
}

const sizes = {};
for (const platform of ['web', 'ios', 'android']) {
  const dir = join(dist, platform, '_expo', 'static', 'js', platform);
  sizes[platform] = walk(dir).reduce((total, f) => total + statSync(f).size, 0);
}

// Each screen has its own web chunk, named after its route by Expo Router
// (asyncRoutes) and holding code (a Metro module): an empty chunk, or a screen
// grouped into the initial bundle, fails.
const routes = walk('app').filter((f) => /\.tsx$/.test(f) && !/\.test\.tsx$/.test(f) && !/_layout\.tsx$/.test(f));
const webDir = join(dist, 'web', '_expo', 'static', 'js', 'web');
const chunks = walk(webDir).map((f) => ({ name: basename(f), code: readFileSync(f, 'utf8') }));
const webChunks = chunks.length;
const wanted = {};
for (const route of routes) wanted[basename(route, '.tsx')] = (wanted[basename(route, '.tsx')] ?? 0) + 1;
const absent = Object.entries(wanted).filter(
  ([name, count]) =>
    chunks.filter(
      (chunk) =>
        chunk.name.startsWith(`${name}-`) &&
        /^[0-9a-f]{32}\.js$/.test(chunk.name.slice(name.length + 1)) &&
        chunk.code.includes('__d('),
    ).length < count,
);
if (absent.length) {
  console.error(
    `bundle-size: no chunk of its own, or an empty one, for ${absent.map(([name]) => name).join(', ')}: screens are not loaded on demand`,
  );
  process.exit(1);
}

if (mode === '--write-reference') {
  writeFileSync(referencePath, `${JSON.stringify(sizes, null, 2)}\n`);
  console.log(`bundle-size: reference written ${JSON.stringify(sizes)}`);
  process.exit(0);
}

const reference = JSON.parse(readFileSync(referencePath, 'utf8'));
let failed = false;
for (const [platform, size] of Object.entries(sizes)) {
  const ref = reference[platform];
  const growth = (size - ref) / ref;
  const line = `${platform}: ${size} bytes (reference ${ref}, ${growth >= 0 ? '+' : ''}${(growth * 100).toFixed(1)} %)`;
  if (growth > MAX_GROWTH) {
    failed = true;
    console.error(
      `bundle-size: ${line} exceeds +${MAX_GROWTH * 100} %; reduce it, or record the new size with 'make bundle-reference' and say why in the commit`,
    );
  } else console.log(`bundle-size: ${line}`);
}
console.log(`bundle-size: ${webChunks} web chunks for ${routes.length} routes (screens loaded on demand)`);
process.exit(failed ? 1 : 0);
