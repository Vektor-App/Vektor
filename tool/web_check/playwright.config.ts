import { defineConfig } from '@playwright/test';

const databaseUrl = process.env.TEST_DATABASE_URL;

if (!databaseUrl || !new URL(databaseUrl).pathname.endsWith('_test')) {
  throw new Error(
    'TEST_DATABASE_URL must name a database that ends with _test',
  );
}

/** Serves a web build in the layout of the server image: bin/server next to
 * migrations/ and web/. */
const serve = (directory: string, webBuild: string, portName: string) => ({
  command: [
    `mkdir -p ${directory}/bin`,
    `ln -sfn "$PWD/../../server/migrations" ${directory}/migrations`,
    `rm -rf ${directory}/web`,
    `cp -R ../../app/build/${webBuild} ${directory}/web`,
    // The workers of the self-test, so they stay out of the build itself.
    `cp -R workers ${directory}/web/web_check`,
    `dart compile exe ../../server/bin/server.dart -o ${directory}/bin/server`,
    `exec ${directory}/bin/server`,
  ].join(' && '),
  env: { DATABASE_URL: databaseUrl, VEKTOR_HTTP_PORT: '0' },
  wait: { stdout: new RegExp(`listening on port (?<${portName}>\\d+)`) },
  gracefulShutdown: { signal: 'SIGTERM' as const, timeout: 10_000 },
});

export default defineConfig({
  testDir: 'tests',
  forbidOnly: !!process.env.CI,
  use: {
    baseURL: `http://localhost:${process.env.VEKTOR_PORT}`,
  },
  webServer: [
    serve('build', 'web', 'vektor_port'),
    // app/integration_test/web/foundation_page.dart
    serve('build/foundation', 'web_foundation', 'foundation_port'),
  ],
});
