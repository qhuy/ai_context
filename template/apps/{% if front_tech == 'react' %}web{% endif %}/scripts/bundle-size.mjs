// Size of the static export (PRF-4): JavaScript and CSS of out/_next/static,
// compared with the reference of scripts/bundle-reference.json; more than +20 %
// fails the build. Also checks that every screen of app/ is a page of its own with
// code of its own, loaded on demand, and prints the fingerprint of the export
// (MNT-2: two builds give the same one, every byte of every file counts).
//
//   node scripts/bundle-size.mjs <out>                    check against the reference
//   node scripts/bundle-size.mjs <out> --write-reference  record the current sizes
//   node scripts/bundle-size.mjs <out> --fingerprint      print the fingerprint only
import { createHash } from 'node:crypto';
import { existsSync, readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { join, relative, sep } from 'node:path';

const [out = 'out', mode] = process.argv.slice(2);
const referencePath = new URL('./bundle-reference.json', import.meta.url);
const MAX_GROWTH = 0.2;

function walk(dir) {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? walk(path) : [path];
  });
}

const files = walk(out).sort();
if (mode === '--fingerprint') {
  const hash = createHash('sha256');
  for (const f of files) hash.update(`${relative(out, f)}\0`).update(readFileSync(f));
  console.log(`sha256:${hash.digest('hex')}`);
  process.exit(0);
}

const sizes = { js: 0, css: 0 };
for (const f of walk(join(out, '_next', 'static'))) {
  if (f.endsWith('.js')) sizes.js += statSync(f).size;
  else if (f.endsWith('.css')) sizes.css += statSync(f).size;
}

// Screens of app/ (page.tsx), by address: route groups (in brackets) are not part of it.
const routes = walk('app')
  .filter((f) => f.endsWith(`${sep}page.tsx`))
  .map((f) =>
    relative('app', f)
      .split(sep)
      .slice(0, -1)
      .filter((part) => !/^\(.*\)$/.test(part))
      .join('/'),
  );
// Code of a page: the scripts its HTML loads. What every page loads is shared; each
// screen must load code of its own, that no other screen loads at its start.
const scripts = (route) => {
  const page = join(out, route, 'index.html');
  if (!existsSync(page)) return null;
  const html = readFileSync(page, 'utf8');
  return new Set([...html.matchAll(/<script[^>]*\ssrc="([^"]+\.js)"/g)].map((m) => m[1]));
};
const loaded = Object.fromEntries(routes.map((route) => [route || '/', scripts(route)]));
const missing = Object.entries(loaded).filter(([, set]) => !set);
if (missing.length) {
  console.error(`bundle-size: no page in ${out} for ${missing.map(([r]) => r).join(', ')}`);
  process.exit(1);
}
const sets = Object.values(loaded);
const shared = new Set([...sets[0]].filter((src) => sets.every((set) => set.has(src))));
const grouped = Object.entries(loaded).filter(
  ([route, set]) =>
    [...set].every((src) => shared.has(src)) ||
    Object.entries(loaded).some(
      ([other, o]) => other !== route && o.size === set.size && [...set].every((s) => o.has(s)),
    ),
);
if (grouped.length) {
  console.error(
    `bundle-size: no code of its own for ${grouped.map(([route]) => route).join(', ')}: screens are not loaded on demand`,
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
for (const [kind, size] of Object.entries(sizes)) {
  const ref = reference[kind];
  const growth = (size - ref) / ref;
  const line = `${kind}: ${size} bytes (reference ${ref}, ${growth >= 0 ? '+' : ''}${(growth * 100).toFixed(1)} %)`;
  if (growth > MAX_GROWTH) {
    failed = true;
    console.error(
      `bundle-size: ${line} exceeds +${MAX_GROWTH * 100} %; reduce it, or record the new size with 'make bundle-reference' and say why in the commit`,
    );
  } else console.log(`bundle-size: ${line}`);
}
console.log(`bundle-size: ${routes.length} screens, each with code of its own (loaded on demand)`);
process.exit(failed ? 1 : 0);
