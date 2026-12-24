import { expect, test } from './csp.ts';

for (const path of ['/', '/plan/2027']) {
  test(`${path} loads with no CSP violation`, async ({ page }) => {
    const response = await page.goto(path);
    expect(response?.headers()['content-security-policy']).toContain(
      "default-src 'none'",
    );

    // Flutter draws on a canvas and builds the DOM text only for this button.
    await page
      .getByRole('button', { name: 'Enable accessibility' })
      .dispatchEvent('click');
    await expect(page.getByText('server is up')).toBeVisible();
  });
}

test('a violation in a page or any worker is noticed', async ({
  page,
  cspViolations,
}) => {
  await page.goto('/');

  await page.evaluate(async () => {
    const worker = '/web_check/violation.js';
    fetch('https://page.invalid').catch(() => {});
    new Worker(`${worker}?dedicated`);
    new SharedWorker(`${worker}?shared`);
    await navigator.serviceWorker.register(`${worker}?service`);
  });

  for (const source of ['page', 'dedicated', 'shared', 'service']) {
    await expect
      .poll(() => cspViolations)
      .toContainEqual(expect.stringContaining(`${source}.invalid`));
  }

  cspViolations.length = 0;
});

test('a violation after the last step fails the test', async ({ page }) => {
  test.fail();

  await page.addInitScript(() => {
    addEventListener('load', () => {
      setTimeout(() => fetch('https://late.invalid').catch(() => {}), 300);
    });
  });
  await page.goto('/');
});

test('the fallback fonts come from the server', async ({ request }) => {
  const script = await (await request.get('/main.dart.js')).text();
  const fonts = script.match(
    /noto(coloremoji|sanssymbols2?)\/[\w./-]+\.woff2/g,
  );
  expect(fonts?.length).toBeGreaterThan(0);

  for (const font of fonts ?? []) {
    const response = await request.get(`/fonts/${font}`);
    expect(response.headers()['content-type'], font).toBe('font/woff2');
  }

  const missing = await request.get('/fonts/notosansjp/v1/missing.woff2');
  expect(missing.status()).toBe(404);
});
