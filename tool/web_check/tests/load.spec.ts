import { randomUUID } from 'node:crypto';
import type { Page } from '@playwright/test';
import { expect, test } from './csp.ts';

/** Like a user: a while after the click Flutter connects to the field and puts
 * its own text there, and what was typed before is lost. */
const type = async (page: Page, label: string, text: string) => {
  const field = page.getByLabel(label);
  await field.click();
  await expect(field).toHaveAttribute('autocomplete', /username|password/);
  await page.keyboard.type(text);
  await expect(field).toHaveValue(text);
};

const signIn = async (page: Page) => {
  // Flutter draws on a canvas and builds the DOM text only for this button.
  await page
    .getByRole('button', { name: 'Enable accessibility' })
    .dispatchEvent('click');
  await expect(page.getByLabel('Server address')).toHaveCount(0);
  const button = page.getByRole('button', { name: 'Sign in' });

  await type(page, 'Password', 'wrong password');
  await type(page, 'Login', `nobody-${randomUUID()}`);
  // Flutter has taken the login over from the field.
  await expect(button).toBeEnabled();
  await button.click();
};

for (const path of ['/', '/plan/2027']) {
  test(`${path} loads with no CSP violation`, async ({ page }) => {
    const response = await page.goto(path);
    expect(response?.headers()['content-security-policy']).toContain(
      "default-src 'none'",
    );

    // Only the server of the page can tell that the login is wrong.
    await signIn(page);
    // The screen reader also announces it.
    await expect(
      page.getByText('Wrong login or password').first(),
    ).toBeVisible();
  });
}

test('without lasting storage the password is not sent', async ({ page }) => {
  await page.addInitScript(() => {
    Reflect.deleteProperty(window, 'SharedWorker');
    Reflect.deleteProperty(window, 'Worker');
  });
  const sent: string[] = [];
  page.on('request', (request) => {
    if (request.method() === 'POST') sent.push(request.url());
  });
  await page.goto('/');

  await signIn(page);

  await expect(
    page.getByText('This browser does not let Vektor keep data'),
  ).toBeVisible();
  expect(sent).toEqual([]);
});

test.describe('self-test', () => {
  const sources = ['page', 'dedicated', 'shared', 'service'];
  test.use({ selfTestSources: sources });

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

    for (const source of sources) {
      await expect
        .poll(() => cspViolations)
        .toContainEqual(expect.stringContaining(`https://${source}.invalid/`));
    }
  });

  test('an undeclared violation after the last step fails the test', async ({
    page,
  }) => {
    test.fail();

    await page.addInitScript(() => {
      addEventListener('load', () => {
        setTimeout(() => fetch('https://late.invalid').catch(() => {}), 300);
      });
    });
    await page.goto('/');
  });
});

test('the parser runs in a worker of the build', async ({ page }) => {
  await page.goto('/');

  const answer = await page.evaluate(
    () =>
      new Promise((resolve, reject) => {
        const task = {
          type: 'notification',
          template: {
            kind: 'notification',
            package: 'com.example.bank',
            amount: 'Purchase (?<amount>[\\d.]+)',
            expenseIf: 'purchase',
            balanceKind: 'available',
          },
          text: 'Purchase 23.60',
          currency: 'EUR',
        };
        const worker = new Worker('/parse_worker.js');
        worker.onerror = () => reject(new Error('The worker does not load'));
        worker.onmessage = ({ data }) => {
          // The first message says that the worker is ready.
          if (data === null) worker.postMessage(JSON.stringify(task));
          else resolve(JSON.parse(data));
        };
      }),
  );

  expect(answer).toMatchObject({
    amount: { minor: -2360, currency: 'EUR' },
    isHold: false,
  });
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
