import { defineConfig } from 'vitest/config';

/**
 * Integration suite: real Postgres + real API process (see
 * test/integration/global-setup.ts). Run with `npm run test:int`.
 */
export default defineConfig({
  test: {
    include: ['test/integration/**/*.int.ts'],
    environment: 'node',
    globals: false,
    globalSetup: ['test/integration/global-setup.ts'],
    testTimeout: 30_000,
    hookTimeout: 120_000,
    // One API + database for the whole run; files share it, so run them serially.
    fileParallelism: false,
  },
});
