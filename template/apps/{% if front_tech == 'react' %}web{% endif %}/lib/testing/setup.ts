import '@testing-library/jest-dom/vitest';

import { cleanup } from '@testing-library/react';

// jsdom computes no layout: a scrolling area (overflow-y-auto) and a row of a
// virtualised list (data-index) report the sizes a browser gives them, and
// scrolling the window does nothing.
const SIZES: Record<string, (element: HTMLElement) => number> = {
  clientHeight: (element) => (element.classList.contains('overflow-y-auto') ? 600 : 0),
  clientWidth: (element) => (element.classList.contains('overflow-y-auto') ? 800 : 0),
  offsetHeight: (element) => (element.hasAttribute('data-index') ? 64 : 0),
};
for (const [name, size] of Object.entries(SIZES)) {
  Object.defineProperty(HTMLElement.prototype, name, {
    configurable: true,
    get(this: HTMLElement) {
      return size(this);
    },
  });
}
window.scrollTo = () => undefined;

// Every test starts with an empty page and without a mocked network: a test that
// needs one installs it.
afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});
