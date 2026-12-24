import { test as base, expect } from '@playwright/test';

export { expect };

const quietMs = 500;

/** Fails a test that ends with a CSP violation in its page or any worker. */
export const test = base.extend<{ cspViolations: string[] }>({
  cspViolations: [
    async ({ browser, context }, use) => {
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

      // Late loading is checked too. Not `networkidle`: for Playwright the
      // script of a shared worker never finishes loading.
      await expect
        .poll(() => Date.now() - lastActivity)
        .toBeGreaterThan(quietMs);
      expect(violations).toEqual([]);
      await session.detach();
    },
    { auto: true },
  ],
});
