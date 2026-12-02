// Real network for the native scenario: restores the fetch of Node.
const network = (globalThis as unknown as { __nodeNetwork: Record<string, unknown> }).__nodeNetwork;
Object.assign(globalThis, network);
