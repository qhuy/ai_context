import { createGate, HOLD_TIMEOUT_MS } from './types';

const request = new Request('https://api.test/v1/notes');

describe('gate of the account deletion', () => {
  beforeEach(() => jest.useFakeTimers());
  afterEach(() => jest.useRealTimers());

  it('is not reopened by an earlier deletion that gives up', async () => {
    const gate = createGate();
    void gate.track(new Promise(() => undefined));
    const first = gate.hold().catch(() => 'given up');
    await jest.advanceTimersByTimeAsync(HOLD_TIMEOUT_MS / 2);
    gate.open();
    const second = gate.hold().catch(() => 'given up');
    await jest.advanceTimersByTimeAsync(HOLD_TIMEOUT_MS / 2);
    await expect(first).resolves.toBe('given up');
    expect(() => gate.check(request)).toThrow();
    await jest.advanceTimersByTimeAsync(HOLD_TIMEOUT_MS / 2);
    await expect(second).resolves.toBe('given up');
    expect(() => gate.check(request)).not.toThrow();
  });
});
