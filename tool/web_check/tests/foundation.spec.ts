import { readFileSync } from 'node:fs';
import { type Page, test as plainTest } from '@playwright/test';
import { expect, test } from './csp.ts';

const url = `http://localhost:${process.env.FOUNDATION_PORT}`;

/** Flutter draws on a canvas and builds the DOM text only for this button. */
const showText = (page: Page) =>
  page
    .getByRole('button', { name: 'Enable accessibility' })
    .dispatchEvent('click');

test('two tabs share the database with no CSP violation', async ({
  context,
  page,
}) => {
  const loaded: string[] = [];
  context.on('response', (response) => {
    loaded.push(new URL(response.url()).pathname);
  });

  await page.goto(url);
  await showText(page);
  await expect(page.getByText('token: null, rev: 0, unsent: 0')).toBeVisible();

  const secondTab = await context.newPage();
  await secondTab.goto(url);
  await showText(secondTab);
  await expect(
    secondTab.getByText('token: test, rev: 1, unsent: 1'),
  ).toBeVisible();

  expect(loaded).toContain('/drift_worker.js');
  expect(loaded).toContain('/sqlite3.wasm');
});

// Without the watch for CSP violations: its debugging session keeps the worker
// of the closed page alive, and that worker keeps the database locked.
plainTest(
  'the data and the token are there after a reload',
  async ({ page }) => {
    await page.goto(url);
    await showText(page);
    await expect(
      page.getByText('token: null, rev: 0, unsent: 0'),
    ).toBeVisible();

    await page.reload();
    await showText(page);
    await expect(
      page.getByText('token: test, rev: 1, unsent: 1'),
    ).toBeVisible();
  },
);

// Playwright opens every page in a private window, so the tests above prove that
// OPFS works there. Other browsers lack it in one, or have no shared workers.
plainTest('IndexedDB is enough', async ({ page }) => {
  await page.addInitScript(() => {
    Reflect.deleteProperty(window, 'SharedWorker');
  });
  await page.route('**/drift_worker.js', async (route) => {
    const response = await route.fetch();
    await route.fulfill({
      response,
      body: `StorageManager.prototype.getDirectory = undefined;
        ${await response.text()}`,
    });
  });
  await page.goto(url);
  await showText(page);
  await expect(page.getByText('token: null, rev: 0, unsent: 0')).toBeVisible();

  const databases = await page.evaluate(() => indexedDB.databases());
  expect(databases).not.toEqual([]);
  await page.reload();
  await showText(page);
  await expect(page.getByText('token: test, rev: 1, unsent: 1')).toBeVisible();
});

test('a browser that keeps no data gets an explanation', async ({ page }) => {
  await page.addInitScript(() => {
    Reflect.deleteProperty(window, 'SharedWorker');
    Reflect.deleteProperty(window, 'Worker');
  });

  await page.goto(url);
  await showText(page);

  await expect(page.getByText('Vektor cannot start')).toBeVisible();
  await expect(page.getByText('does not let Vektor keep data')).toBeVisible();
});

test('a file is read, understood in a worker and saved', async ({ page }) => {
  await page.goto(`${url}/?files`);
  await showText(page);
  await expect(page.getByText('No file')).toBeVisible();

  const text = 'Purchase 23.60 EUR';
  const chooser = page.waitForEvent('filechooser');
  const download = page.waitForEvent('download');
  await page.getByRole('button', { name: 'Open' }).click();
  await (await chooser).setFiles({
    name: 'bank.json',
    mimeType: 'application/json',
    buffer: Buffer.from(text),
  });

  await expect(page.getByText('Amount: -2360')).toBeVisible();
  const saved = await download;
  expect(saved.suggestedFilename()).toBe('copy.json');
  expect(readFileSync(await saved.path(), 'utf8')).toBe(text);
});

/** Which fonts the page loads, and which pages have a character without one. */
const watchFonts = (page: Page) => {
  const fonts: string[] = [];
  const undrawn: string[] = [];
  page.on('response', (response) => {
    const { pathname } = new URL(response.url());
    if (pathname.startsWith('/fonts/')) {
      fonts.push(`${response.status()} ${pathname}`);
    }
  });
  page.on('console', (message) => {
    if (message.text().includes('Could not find a set of Noto fonts')) {
      undrawn.push(page.url());
    }
  });

  return { fonts, undrawn };
};

test('the sign of every currency is drawn', async ({ page }) => {
  test.slow();

  const source = readFileSync(
    '../../packages/vektor_core/lib/src/money/currency.dart',
    'utf8',
  );
  const codes = [...source.matchAll(/^ {2}'([A-Z]{3})'/gm)].map((m) => m[1]);
  expect(codes.length).toBeGreaterThan(150);
  const signs = codes.map((currency) =>
    new Intl.NumberFormat('en', {
      style: 'currency',
      currency,
      currencyDisplay: 'narrowSymbol',
    })
      .formatToParts(1)
      .find((part) => part.type === 'currency'),
  );
  const texts = new Set(signs.map((sign) => sign?.value ?? ''));
  expect(texts).toContain('₴');

  const { fonts, undrawn } = watchFonts(page);

  // Every sign alone: the engine picks a font for all the characters of a page,
  // and one of several fonts may have the sign. ASCII needs no other font.
  for (const text of texts) {
    if (/^[ -~]+$/.test(text)) continue;

    await page.goto(`${url}/?text=${encodeURIComponent(text)}`);
    await showText(page);
    await expect(page.getByText(text)).toBeVisible();
    await page.waitForLoadState('networkidle');
  }

  expect(fonts).not.toEqual([]);
  expect(fonts.filter((font) => !font.startsWith('200 '))).toEqual([]);
  expect(undrawn).toEqual([]);
});

test('a name with an emoji is drawn', async ({ page }) => {
  const { fonts, undrawn } = watchFonts(page);
  const name = 'Кава з друзями ☕🥐 👨‍👩‍👧 🇺🇦';

  await page.goto(`${url}/?text=${encodeURIComponent(name)}`);
  await showText(page);
  await expect(page.getByText(name)).toBeVisible();
  await page.waitForLoadState('networkidle');

  expect(fonts).toContainEqual(expect.stringMatching(/^200 .*notocoloremoji/));
  expect(fonts.filter((font) => !font.startsWith('200 '))).toEqual([]);
  expect(undrawn).toEqual([]);
});
