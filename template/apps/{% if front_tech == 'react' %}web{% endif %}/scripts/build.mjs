// make build: the production build of the web app (static export in out/), twice
// from scratch, each page with its Content-Security-Policy (scripts/csp.mjs); both
// must give the same bytes (MNT-2, build configuration of § 7), then the bundle size
// is checked against its reference (PRF-4).
//
//   node scripts/build.mjs            build twice, compare, check the size
//   node scripts/build.mjs --no-size  same, without the size check (make bundle-reference)
import { execFileSync } from 'node:child_process';
import { renameSync, rmSync } from 'node:fs';

const env = { ...process.env, NEXT_TELEMETRY_DISABLED: '1' };
const fingerprint = (dir) =>
  execFileSync('node', ['scripts/bundle-size.mjs', dir, '--fingerprint'], { encoding: 'utf8' }).trim();
function build() {
  // No cache of an earlier build: each build starts from the sources only.
  for (const dir of ['.next', 'out']) rmSync(dir, { recursive: true, force: true });
  execFileSync('npx', ['next', 'build'], { stdio: 'inherit', env });
  // The address of the back has been checked by lib/config while the pages were built.
  execFileSync('node', ['scripts/csp.mjs', 'out', process.env.PUBLIC_BASE_URL ?? ''], { stdio: 'inherit' });
  execFileSync('node', ['scripts/csp.mjs', 'out', '--check'], { stdio: 'inherit' });
}

build();
rmSync('out-check', { recursive: true, force: true });
renameSync('out', 'out-check');
build();
const [first, second] = [fingerprint('out-check'), fingerprint('out')];
rmSync('out-check', { recursive: true, force: true });
if (first !== second) {
  console.error(`build: the build is not reproducible (${first}, then ${second})`);
  process.exit(1);
}
console.log(`build: same fingerprint twice (${second})`);
if (!process.argv.includes('--no-size')) execFileSync('node', ['scripts/bundle-size.mjs', 'out'], { stdio: 'inherit' });
