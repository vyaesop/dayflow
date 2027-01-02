import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    include: ['src/**/*.spec.ts', 'test/**/*.spec.ts'],
    exclude: ['test/integration/**', 'node_modules/**'],
    environment: 'node',
    globals: false,
    setupFiles: ['src/config/zod-messages.ts'],
  },
});
