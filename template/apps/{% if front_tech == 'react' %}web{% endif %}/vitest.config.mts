import { fileURLToPath } from 'node:url';

import { defineConfig } from 'vitest/config';

// Unit and component tests (Vitest + Testing Library, jsdom). Coverage >= 80 % of
// the lines of the business logic (features/) and of the session (lib/auth/), each
// on its own, and of the whole measured code (QLT-2); the run fails below.
export default defineConfig({
  resolve: {
    alias: [
      {
        find: /^@api-client\//,
        replacement: fileURLToPath(new URL('../../packages/api-client/src/', import.meta.url)),
      },
      { find: /^@\//, replacement: fileURLToPath(new URL('./', import.meta.url)) },
    ],
  },
  test: {
    environment: 'jsdom',
    globals: true,
    setupFiles: ['./lib/testing/setup.ts'],
    include: ['**/*.test.{ts,tsx}'],
    exclude: ['node_modules/**', 'e2e/**', '.next/**', 'out/**'],
    css: false,
    coverage: {
      provider: 'v8',
      include: [
        'lib/api/**/*.{ts,tsx}',
        'lib/auth/**/*.{ts,tsx}',
        'lib/config/**/*.{ts,tsx}',
        'lib/i18n/**/*.{ts,tsx}',
        'features/**/*.{ts,tsx}',
      ],
      exclude: ['**/*.test.{ts,tsx}', '**/index.ts'],
      reporter: ['text-summary', 'lcov'],
      thresholds: { lines: 80, 'features/**': { lines: 80 }, 'lib/auth/**': { lines: 80 } },
    },
  },
});
