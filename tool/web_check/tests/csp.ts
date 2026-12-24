import { test as base, expect } from '@playwright/test';

export { expect };

const quietMs = 500;
const busyMs = 100;

type Fixtures = {
  /** Names of `https://<name>.invalid/` addresses that a self-test requests. */
  selfTestSources: string[];
  cspViolations: string[];
};

/** Fails a test that ends with a CSP violation in its page or any worker. */
export const test = base.extend<Fixtures>({
  selfTestSources: [[], { option: true }],
  cspViolations: [
    async ({ browser, context, selfTestSources }, use) => {
      const violations: string[] = [];
      // Playwright reports no violations of workers, and the session of a page
      // does not see shared and service workers, so the browser is asked.
      const session = await browser.newBrowserCDPSession();
      // A target may be gone before the answer.
      const ignore = () => {};

      session.on('Target.targetCreated', ({ targetInfo }) => {
        session
          .send('Target.attachToTarget', { targetId: targetInfo.targetId })
          .catch(ignore);
      });
      session.on('Target.attachedToTarget', ({ sessionId }) => {
        // Also sends the entries logged before.
        const message = JSON.stringify({ id: 1, method: 'Log.enable' });
        session
          .send('Target.sendMessageToTarget', { sessionId, message })
          .catch(ignore);
      });
      session.on('Target.receivedMessageFromTarget', ({ message }) => {
        const text = JSON.parse(message).params?.entry?.text;
        if (text?.includes('Content Security Policy')) violations.push(text);
      });
      await session.send('Target.setDiscoverTargets', { discover: true });

      let lastActivity = Date.now();
      const touch = () => {
        lastActivity = Date.now();
      };
      context.on('request', touch);
      context.on('requestfinished', touch);

      await use(violations);

      // Late loading is checked too: the end is `quietMs` without a request and
      // with a page that answers at once. A page busy with its first frame has
      // not run its next requests yet. Not `networkidle`: for Playwright the
      // script of a shared worker never finishes loading.
      await expect
        .poll(
          async () => {
            const asked = Date.now();
            await Promise.all(context.pages().map((p) => p.evaluate(() => 0)));
            if (Date.now() - asked > busyMs) touch();

            return Date.now() - lastActivity;
          },
          { intervals: [busyMs], timeout: 20_000 },
        )
        .toBeGreaterThan(quietMs);
      // One violation comes several times, from the page and from its worker,
      // at any moment.
      const unexpected = violations.filter(
        (text) =>
          !selfTestSources.some((name) =>
            text.includes(`https://${name}.invalid/`),
          ),
      );
      expect(unexpected).toEqual([]);
      await session.detach();
    },
    { auto: true },
  ],
});
