// Whether a Node version (this one by default) is in engines.node of package.json,
// the range every dependency accepts: exit 0 if so, 1 otherwise. Read by the
// Makefile before any dependency is installed, so it has none: it knows the forms of
// that range only (`^x.y.z`, `>=x.y.z`, joined by `||`).
//
//   node scripts/node-supported.mjs [version]
import { readFileSync } from 'node:fs';

const range = JSON.parse(readFileSync(new URL('../package.json', import.meta.url), 'utf8')).engines.node;
const parse = (v) => v.replace(/^v/, '').split('.').map(Number);
const compare = (a, b) => a[0] - b[0] || a[1] - b[1] || a[2] - b[2];
const version = parse(process.argv[2] ?? process.versions.node);

const ok = range.split('||').some((part) => {
  const bound = part.trim();
  const at = parse(bound.replace(/^(\^|>=)/, ''));
  if (at.length !== 3 || at.some(Number.isNaN)) throw new Error(`node-supported: unknown range ${bound}`);
  if (bound.startsWith('>=')) return compare(version, at) >= 0;
  if (bound.startsWith('^')) return version[0] === at[0] && compare(version, at) >= 0;
  throw new Error(`node-supported: unknown range ${bound}`);
});
process.exit(ok ? 0 : 1);
