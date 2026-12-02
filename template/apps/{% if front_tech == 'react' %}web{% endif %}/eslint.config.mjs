// Static analysis (MNT-1): the Next.js configuration (Core Web Vitals, TypeScript,
// accessibility of JSX), zero warning accepted. Architecture boundaries and the
// other rules of tech-react.md: scripts/check-architecture.mjs.
import { defineConfig, globalIgnores } from 'eslint/config';
import nextVitals from 'eslint-config-next/core-web-vitals';
import nextTs from 'eslint-config-next/typescript';

export default defineConfig([
  ...nextVitals,
  ...nextTs,
  globalIgnores(['.next/**', 'out/**', 'out-check/**', 'coverage/**', 'e2e/report/**', 'next-env.d.ts']),
  {
    rules: {
      'no-console': 'error',
      'no-eval': 'error',
      'no-implied-eval': 'error',
      'no-new-func': 'error',
      '@typescript-eslint/no-explicit-any': 'error',
    },
  },
  // Command-line scripts report on the console.
  { files: ['scripts/**/*.mjs'], rules: { 'no-console': 'off' } },
]);
