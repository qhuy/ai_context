import { execFileSync } from 'node:child_process';
import { join } from 'node:path';

// The Makefile runs on this machine only with a Node that every dependency accepts
// (engines.node of package.json), otherwise in the Node image (R2-6).
const supported = (version: string) => {
  try {
    execFileSync('node', [join(__dirname, 'node-supported.mjs'), version], { stdio: 'ignore' });
    return true;
  } catch {
    return false;
  }
};

describe('local Node supported (engines.node)', () => {
  it.each(['22.22.2', '22.30.0', '24.15.0', '24.20.1', '26.0.0', '27.1.0'])('accepts %s', (version) => {
    expect(supported(version)).toBe(true);
  });

  it.each(['22.22.0', '22.22.1', '22.21.9', '23.11.0', '24.12.0', '24.14.9', '25.2.1', '20.19.0'])(
    'refuses %s',
    (version) => {
      expect(supported(version)).toBe(false);
    },
  );
});
