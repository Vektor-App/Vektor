import { randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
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

/** Flutter draws on a canvas and builds the DOM text only for this button. */
const enableText = (page: Page) =>
  page
    .getByRole('button', { name: 'Enable accessibility' })
    .dispatchEvent('click');

const signIn = async (page: Page) => {
  await enableText(page);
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

const tabIcons = {
  warmRoad: '/favicon.png',
  sea: '/favicon-sea.png',
  forest: '/favicon-forest.png',
  graphite: '/favicon-graphite.png',
};

// S-34d, AC-210.
for (const [palette, icon] of Object.entries(tabIcons)) {
  test(`S-34d: ${icon} is a PNG`, async ({ request }) => {
    const response = await request.get(icon);

    expect(response.status()).toBe(200);
    expect(response.headers()['content-type']).toBe('image/png');
  });

  for (const isFollowing of [true, false]) {
    const expected = isFollowing ? icon : tabIcons.warmRoad;

    test(`S-34d: ${palette}, switch ${isFollowing}: ${expected}`, async ({
      page,
    }) => {
      // As `shared_preferences` saves them: the key as it is, the value as JSON.
      await page.addInitScript(
        ([palette, isFollowing]) => {
          localStorage.setItem('palette', JSON.stringify(palette));
          localStorage.setItem('iconFollowsTheme', JSON.stringify(isFollowing));
        },
        [palette, isFollowing] as const,
      );
      await page.goto('/');
      await enableText(page);
      // The icon is set before the first screen.
      await expect(page.getByRole('button', { name: 'Sign in' })).toBeVisible();

      await expect(page.locator('link[rel=icon]')).toHaveAttribute(
        'href',
        expected,
      );
    });
  }
}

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

/** What the worker of the build answers: `[json, file, …]`, or null. */
const parse = (page: Page, task: object, file?: string) =>
  page.evaluate(
    ([task, file]) =>
      new Promise((resolve, reject) => {
        const worker = new Worker('/parse_worker.js');
        const answers: unknown[] = [];
        worker.onerror = () => reject(new Error('The worker does not load'));
        worker.onmessage = ({ data }) => {
          // The first message says that everything is loaded.
          answers.push(data);
          if (answers.length < 2) return;

          const [json, ...files] = data ?? [null];
          resolve({
            started: answers[0],
            result: JSON.parse(json),
            files: files.map((bytes: Uint8Array) =>
              new TextDecoder().decode(bytes),
            ),
          });
        };
        worker.postMessage([
          JSON.stringify(task),
          ...(file
            ? [Uint8Array.from(atob(file), (byte) => byte.charCodeAt(0))]
            : []),
        ]);
      }),
    [task, file] as const,
  );

test('the parser runs in a worker of the build', async ({ page }) => {
  await page.goto('/');

  const answer = await parse(page, {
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
  });

  expect(answer).toMatchObject({
    started: null,
    result: { amount: { minor: -2360, currency: 'EUR' }, isHold: false },
  });
});

const statement = readFileSync(
  new URL(
    '../../../app/test/fixtures/statements/password_aes256.pdf',
    import.meta.url,
  ),
).toString('base64');

test('a PDF with a password opens in a worker of the build', async ({
  page,
}) => {
  const loaded: string[] = [];
  page.on('request', (request) => loaded.push(request.url()));
  await page.goto('/');
  expect(loaded.join()).not.toContain('pdfium');

  const open = (password: string) =>
    parse(page, { type: 'unpack', password }, statement);

  expect(await open('wrong')).toMatchObject({
    result: { error: 'wrongPassword' },
  });
  expect(await open('пароль-1')).toMatchObject({
    result: { files: [{}, { name: 'statement.pdf' }, { name: 'lines.csv' }] },
    files: ['Date;Amount;Text\n2026-12-01;-23.60;Grocery store\n'],
  });
});

test('a statement in a PDF is imported in workers of the build', async ({
  page,
}) => {
  await page.goto('/');

  const { result } = (await parse(
    page,
    { type: 'unpack', password: 'пароль-1' },
    statement,
  )) as { result: { files: { pages?: unknown }[] } };
  const answer = await parse(page, {
    type: 'statement',
    template: {
      kind: 'statement',
      fileType: 'pdf',
      header: 'Grocery store',
      columnStarts: [40, 140, 380],
      decimal: 'point',
      dateFormat: 'yyyy-MM-dd',
      date: 1,
      description: [2],
      amount: 3,
      sign: 'minusIsExpense',
    },
    unpacked: result.files.filter((file) => file.pages),
    currency: 'EUR',
    today: '2026-12-20',
  });

  expect(answer).toMatchObject({
    result: {
      lines: [
        [1, -2360, '2026-12-01', 'Grocery store', null, 'Grocery store'],
        [2, 150000, '2026-12-02', null, null, '1 500.00'],
      ],
      unparsed: [],
    },
  });
});

test('pdfium that does not load is an answer, not a wait', async ({ page }) => {
  await page.context().route('**/pdfium.wasm', (route) => route.abort());
  await page.goto('/');

  expect(await parse(page, { type: 'unpack' }, statement)).toMatchObject({
    result: null,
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
