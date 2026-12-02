// make build (EXP-2, MNT-2, PRF-4): exports the bundle of each platform (web,
// iOS, Android) one after the other into dist/, twice, compares the two
// fingerprints, then checks the bundle sizes against their reference.
import { execFileSync } from 'node:child_process';
import { chmodSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';

// Expo compiles the bundle from a temporary folder with a random name, which the Hermes
// compiler writes into the bytecode. This relay, at the place Expo provides for another
// compiler, runs the same one on the relative name: the bytecode is the same every time.
const require = createRequire(join(process.cwd(), 'package.json'));
const compilers = { darwin: 'osx-bin/hermesc', linux: 'linux64-bin/hermesc', win32: 'win64-bin/hermesc.exe' };
const fromReactNative = createRequire(require.resolve('react-native/package.json'));
const hermesc = join(
  dirname(fromReactNative.resolve('hermes-compiler/package.json')),
  'hermesc',
  compilers[process.platform],
);
const relay = mkdtempSync(join(tmpdir(), 'hermes-relay-'));
mkdirSync(join(relay, 'build', 'bin'), { recursive: true });
const relayBin = join(relay, 'build', 'bin', 'hermesc');
writeFileSync(
  relayBin,
  `#!${process.execPath}
const { spawnSync } = require('child_process');
const { basename, dirname, isAbsolute } = require('path');
const args = process.argv.slice(2);
const source = args.find((arg) => arg.endsWith('index.js'));
const short = args.map((arg) => (isAbsolute(arg) && dirname(arg) === dirname(source) ? basename(arg) : arg));
process.exit(spawnSync(${JSON.stringify(hermesc)}, short, { cwd: dirname(source), stdio: 'inherit' }).status ?? 1);
`,
);
chmodSync(relayBin, 0o755);
process.env.REACT_NATIVE_OVERRIDE_HERMES_DIR = relay;
process.on('exit', () => rmSync(relay, { recursive: true, force: true }));

const PLATFORMS = ['web', 'ios', 'android'];
const run = (args) => execFileSync('npx', args, { stdio: ['ignore', 'pipe', 'inherit'], encoding: 'utf8' });

function exportAll(dir) {
  rmSync(dir, { recursive: true, force: true });
  for (const platform of PLATFORMS) {
    run(['expo', 'export', '--platform', platform, '--output-dir', `${dir}/${platform}`]);
  }
  return run(['node', 'scripts/bundle-size.mjs', dir, '--fingerprint']).trim();
}

const first = exportAll('dist');
const second = exportAll('dist-check');
rmSync('dist-check', { recursive: true, force: true });
if (first !== second) {
  console.error(`build: two exports differ (${first} then ${second}): the build is not reproducible`);
  process.exit(1);
}
console.log(`build: web, iOS and Android exported twice, same fingerprint ${first}`);
// `make bundle-reference` records the new sizes: the old reference does not stop it.
if (!process.argv.includes('--no-size'))
  execFileSync('node', ['scripts/bundle-size.mjs', 'dist'], { stdio: 'inherit' });
