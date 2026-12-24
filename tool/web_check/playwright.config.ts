import { defineConfig } from '@playwright/test';

const databaseUrl = process.env.TEST_DATABASE_URL;

if (!databaseUrl || !new URL(databaseUrl).pathname.endsWith('_test')) {
  throw new Error(
    'TEST_DATABASE_URL must name a database that ends with _test',
  );
}

export default defineConfig({
  testDir: 'tests',
  forbidOnly: !!process.env.CI,
  use: {
    baseURL: `http://localhost:${process.env.VEKTOR_PORT}`,
  },
  webServer: {
    // The layout of the server image: bin/server next to migrations/ and web/.
    // The web build is a copy, so the workers of the self-test stay out of it.
    command: [
      'mkdir -p build/bin',
      'ln -sfn ../../../server/migrations build/migrations',
      'rm -rf build/web',
      'cp -R ../../app/build/web build/web',
      'cp -R workers build/web/web_check',
      'dart compile exe ../../server/bin/server.dart -o build/bin/server',
      'exec build/bin/server',
    ].join(' && '),
    env: { DATABASE_URL: databaseUrl, VEKTOR_HTTP_PORT: '0' },
    wait: { stdout: /listening on port (?<vektor_port>\d+)/ },
    gracefulShutdown: { signal: 'SIGTERM', timeout: 10_000 },
  },
});
