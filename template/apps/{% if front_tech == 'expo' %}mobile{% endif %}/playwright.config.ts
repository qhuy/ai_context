import { defineConfig, devices } from '@playwright/test';

const WEB_URL = process.env.WEB_APP_URL ?? 'http://localhost:3000';

// Web scenario of the pair (CTR-5, AUT-6, UX-2): the exported web app served on the
// web port of the front (WEB_APP_URL of the back, 3000), the back on PUBLIC_BASE_URL
// and the development identity provider of infra/compose.yaml.
export default defineConfig({
  testDir: './e2e',
  // e2e/native.live.test.ts belongs to Jest (jest.e2e.config.js).
  testMatch: '**/*.spec.ts',
  outputDir: './e2e/report',
  timeout: 120_000,
  retries: 0,
  workers: 1,
  reporter: [['list']],
  use: { baseURL: WEB_URL, trace: 'retain-on-failure', ...devices['Desktop Chrome'] },
  webServer: {
    command: `node scripts/serve-web.mjs dist/web ${new URL(WEB_URL).port}`,
    url: WEB_URL,
    reuseExistingServer: false,
  },
});
