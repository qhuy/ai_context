import { defineConfig, devices } from '@playwright/test';

const WEB_URL = process.env.WEB_APP_URL ?? 'http://localhost:3000';

// Web scenario of the pair (CTR-5, AUT-6, UX-2): the static export (out/) served
// on WEB_APP_URL (the address the back sends the browser back to, port 3000), the
// back on PUBLIC_BASE_URL and the development identity provider of infra/compose.yaml.
export default defineConfig({
  testDir: './e2e',
  testMatch: '**/*.spec.ts',
  outputDir: './e2e/report',
  timeout: 120_000,
  retries: 0,
  workers: 1,
  reporter: [['list']],
  use: { baseURL: WEB_URL, trace: 'retain-on-failure', ...devices['Desktop Chrome'] },
  webServer: {
    command: `node scripts/serve-web.mjs out ${new URL(WEB_URL).port}`,
    url: WEB_URL,
    reuseExistingServer: false,
  },
});
