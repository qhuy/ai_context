import { AxeBuilder } from '@axe-core/playwright';
import { expect, test, type Locator, type Page } from '@playwright/test';

// Test user of the development realm (infra/idp/realm-app.json).
const USER = { name: process.env.E2E_USER ?? 'alice', password: process.env.E2E_PASSWORD ?? 'dev-only-alice' };
const API = process.env.PUBLIC_BASE_URL ?? 'http://localhost:8000';

async function expectAccessible(page: Page) {
  // Colours are measured once the transitions of a theme change have ended.
  await page.waitForFunction(() => document.getAnimations().every((a) => a.playState !== 'running'));
  const result = await new AxeBuilder({ page })
    .withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'wcag22aa'])
    .analyze();
  expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target.join(' ')).join(', ')}`)).toEqual([]);
}

// Every control is at least 44 × 44 (UX-2, WCAG 2.5.5).
async function expectTargetSizes(page: Page) {
  const small = await page.$$eval('[role=button], button, a[href], input, textarea', (nodes) =>
    nodes
      .map((n) => ({
        label: n.getAttribute('aria-label') ?? n.textContent ?? n.tagName,
        box: n.getBoundingClientRect(),
      }))
      .filter(({ box }) => box.width > 0 && (box.width < 44 || box.height < 44))
      .map(({ label, box }) => `${label} ${Math.round(box.width)}x${Math.round(box.height)}`),
  );
  expect(small).toEqual([]);
}

// No session datum reachable from JavaScript (AUT-6).
async function expectNoTokenInTheBrowser(page: Page) {
  const seen = await page.evaluate(async () => ({
    local: Object.keys(localStorage),
    session: Object.keys(sessionStorage),
    cookie: document.cookie,
    databases: indexedDB.databases ? (await indexedDB.databases()).map((d) => d.name) : [],
  }));
  expect(seen).toEqual({ local: [], session: [], cookie: '', databases: [] });
}

// Reaches a control with the keyboard alone, then checks that it has the focus.
async function tabTo(page: Page, target: Locator, key: 'Tab' | 'Shift+Tab' = 'Tab') {
  for (let presses = 0; presses < 40; presses += 1) {
    if (await target.evaluate((node) => node === document.activeElement)) return;
    await page.keyboard.press(key);
  }
  throw new Error(`not reachable with ${key}: ${String(target)}`);
}

async function press(page: Page, target: Locator, key: 'Tab' | 'Shift+Tab' = 'Tab') {
  await expect(target).toBeVisible();
  await tabTo(page, target, key);
  await page.keyboard.press('Enter');
}

// A phone, a tablet and a desktop, upright and lying: nothing overflows sideways and
// every control of the screen can be brought into view.
const FORMATS = [
  { width: 360, height: 640 },
  { width: 640, height: 360 },
  { width: 820, height: 1180 },
  { width: 1180, height: 820 },
  { width: 1280, height: 720 },
];

async function checkScreen(page: Page) {
  await expectAccessible(page);
  expect(await page.locator('object, embed, applet, iframe, frame').count(), 'no plugin content (ASVS V1.14.6)').toBe(
    0,
  );
  for (const size of FORMATS) {
    await page.setViewportSize(size);
    const name = `${size.width}x${size.height}`;
    await expectTargetSizes(page);
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth), name).toBe(true);
    for (const control of await page
      .locator('[role=button]:visible, a[href]:visible, input:visible, textarea:visible')
      .all()) {
      await control.scrollIntoViewIfNeeded();
      const box = await control.boundingBox();
      const inside =
        box &&
        box.y >= -1 &&
        box.y + Math.min(box.height, 44) <= size.height + 1 &&
        box.x >= -1 &&
        box.x + box.width <= size.width + 1;
      expect(inside, `${name}: ${await control.getAttribute('aria-label')} ${JSON.stringify(box)}`).toBeTruthy();
    }
  }
}

// The same checks in the light and in the dark colour scheme of the system (UX-1, UX-2).
async function checkBothThemes(page: Page) {
  await checkScreen(page);
  await page.emulateMedia({ colorScheme: 'dark' });
  await checkScreen(page);
  await page.emulateMedia({ colorScheme: 'light' });
}

test('sign-in, notes and sign-out, keyboard only', async ({ page, context }) => {
  const modifying: { method: string; csrf: string | null; url: string }[] = [];
  page.on('request', (request) => {
    if (request.url().startsWith(API) && !['GET', 'HEAD', 'OPTIONS'].includes(request.method())) {
      modifying.push({ method: request.method(), csrf: request.headers()['x-csrf-token'] ?? null, url: request.url() });
    }
  });
  // Nothing is loaded from elsewhere, nothing sensitive travels in an address.
  const ISSUER = process.env.OIDC_ISSUER ?? 'http://localhost:8080/realms/app';
  const allowed = [test.info().project.use.baseURL ?? '', API, ISSUER].map((url) => new URL(url).origin);
  const elsewhere: string[] = [];
  const inAddress: string[] = [];
  page.on('request', (request) => {
    const url = new URL(request.url());
    if (['http:', 'https:'].includes(url.protocol) && !allowed.includes(url.origin)) elsewhere.push(request.url());
    if (url.origin === new URL(API).origin && url.pathname.startsWith('/v1/')) {
      for (const name of url.searchParams.keys())
        if (!['limit', 'cursor'].includes(name)) inAddress.push(request.url());
    }
    if (/eyJ[A-Za-z0-9_-]{10,}\.|access_token=|refresh_token=|csrf/i.test(url.search)) inAddress.push(request.url());
  });
  // Content-Security-Policy of every page (scripts/csp.mjs): nothing it blocks along the way.
  const blocked: string[] = [];
  page.on('console', (message) => {
    if (message.type() === 'error' && /Content Security Policy/i.test(message.text())) blocked.push(message.text());
  });
  const signIn = page.getByRole('button', { name: 'Sign in' });
  const profile = page.getByRole('link', { name: 'Profile' });

  // The first reading of the session fails: neither signed in nor signed out, and the
  // screen offers a new attempt (R1-8).
  await page.route(`${API}/auth/session`, (route) =>
    route.fulfill({ status: 503, contentType: 'application/problem+json', body: '{"code":"unavailable"}' }),
  );
  await page.goto('/');
  await expect(page.getByText('Your session could not be checked: the service does not answer.')).toBeVisible();
  await page.unroute(`${API}/auth/session`);
  await press(page, page.getByRole('button', { name: 'Try again' }));
  await expect(signIn).toBeVisible();
  expect(await page.locator('meta[http-equiv="Content-Security-Policy"]').getAttribute('content')).toContain(
    "script-src 'self' 'sha256-",
  );
  expect(
    await page.locator('meta[name="referrer"]').getAttribute('content'),
    'referrer policy of the pages (ASVS V14.4.6)',
  ).toBe('strict-origin-when-cross-origin');
  await checkBothThemes(page);
  await press(page, signIn);

  // Identity provider of infra/compose.yaml, reached through GET /auth/login of the back.
  await page.locator('#username').fill(USER.name);
  await page.locator('#password').fill(USER.password);
  await page.keyboard.press('Enter');

  await expect(profile).toBeVisible({ timeout: 30_000 });
  const session = (await context.cookies(API)).find((c) => c.name === '__Host-session');
  expect(session).toMatchObject({ httpOnly: true, secure: true });
  expect(['Lax', 'Strict']).toContain(session?.sameSite);
  await expectNoTokenInTheBrowser(page);

  // example:begin
  const title = `Note ${Date.now()}`;
  const row = page.getByRole('link', { name: new RegExp(`^${title}`) });
  await checkScreen(page);
  await press(page, page.getByRole('link', { name: 'New note' }));
  await expect(page.getByLabel('Title')).toBeVisible();
  await checkBothThemes(page);
  // The validation error of the form, announced and readable in both themes.
  await press(page, page.getByRole('button', { name: 'Save' }));
  await expect(page.getByText('The title is required.')).toBeVisible();
  await checkBothThemes(page);
  await tabTo(page, page.getByLabel('Title'));
  await page.keyboard.type(title);
  await page.keyboard.press('Tab');
  await page.keyboard.type('Written from the web scenario');
  await tabTo(page, page.getByRole('button', { name: 'Save' }));
  await page.keyboard.press('Shift+Tab');
  await expect(page.getByLabel('Content')).toBeFocused();
  await press(page, page.getByRole('button', { name: 'Save' }));
  await press(page, row);
  await expect(page.getByLabel('Title')).toHaveValue(title);
  await checkBothThemes(page);
  await press(page, page.getByRole('button', { name: 'Delete' }));
  await expect(page.getByRole('link', { name: 'New note' })).toBeVisible();
  await expect(row).toHaveCount(0);
  // example:end
  await checkScreen(page);

  // Dark theme: same page, the colour scheme of the system.
  await page.emulateMedia({ colorScheme: 'dark' });
  await page.reload();
  await expect(profile).toBeVisible();
  await checkScreen(page);
  await press(page, profile, 'Shift+Tab');
  await expect(page.getByText('Identifier')).toBeVisible();
  await checkScreen(page);
  await page.emulateMedia({ colorScheme: 'light' });
  await checkScreen(page);
  await press(page, page.getByRole('button', { name: 'Sign out' }));
  await expect(signIn).toBeVisible();

  expect(blocked, 'no violation of the Content-Security-Policy').toEqual([]);
  expect(elsewhere).toEqual([]);
  expect(inAddress).toEqual([]);
  expect(modifying.length).toBeGreaterThan(0);
  for (const request of modifying) expect(request.csrf, `${request.method} ${request.url}`).toMatch(/.+/);
  const after = await page.request.get(`${API}/auth/session`);
  expect(await after.json()).toMatchObject({ authenticated: false });
  await expectNoTokenInTheBrowser(page);
});

// Validation of PRV-1 against the back: a reading already sent when the account is
// deleted must not bring it back. The test of the template then reads the database. Uses the second test user, so the first scenario keeps its account.
test('account deletion waits for the requests already sent', async ({ page }) => {
  await page.goto('/');
  await page.getByRole('button', { name: 'Sign in' }).click();
  await page.locator('#username').fill(process.env.E2E_USER_2 ?? 'bob');
  await page.locator('#password').fill(process.env.E2E_PASSWORD_2 ?? 'dev-only-bob');
  await page.keyboard.press('Enter');
  await page.getByRole('link', { name: 'Profile' }).click();
  await expect(page.getByText('Identifier')).toBeVisible({ timeout: 30_000 });

  // The next reading of the profile reaches the back three seconds late.
  const order: string[] = [];
  let delayed = 0;
  await page.route(`${API}/v1/me`, async (route) => {
    const method = route.request().method();
    if (method === 'GET') {
      delayed += 1;
      await new Promise((resolve) => setTimeout(resolve, 3_000));
    }
    if (method !== 'OPTIONS') order.push(method);
    await route.continue();
  });
  await page.clock.install();
  await page.clock.fastForward(31_000);
  // Back to the page after a while: the profile is read again.
  await page.evaluate(() => window.dispatchEvent(new Event('visibilitychange')));
  await expect.poll(() => delayed).toBeGreaterThan(0);
  await page.getByRole('button', { name: 'Delete my account' }).click();
  await page.getByRole('button', { name: 'Confirm the permanent deletion' }).click();
  await page.clock.resume();
  await expect(page.getByRole('button', { name: 'Sign in' })).toBeVisible({ timeout: 20_000 });
  expect(order).toEqual(['GET', 'DELETE']);
});
