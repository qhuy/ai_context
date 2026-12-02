// Static analysis (MNT-1): the Expo configuration, zero warning accepted. ESLint is
// called directly: `expo lint` exits 0 without a word when ESLint itself fails.
// Architecture boundaries: scripts/check-architecture.mjs.
const { defineConfig } = require('eslint/config');
const expoConfig = require('eslint-config-expo/flat');

module.exports = defineConfig([
  { ignores: ['dist/**', 'dist-check/**', 'coverage/**', 'e2e/report/**', '.expo/**'] },
  expoConfig,
  // Generated types of the contract are outside this folder: only their types are read.
  {
    rules: {
      'import/no-unresolved': ['error', { ignore: ['^@api-client/'] }],
      'no-console': 'error',
      'no-eval': 'error',
      'no-implied-eval': 'error',
      'no-new-func': 'error',
    },
  },
  { files: ['**/*.{ts,tsx}'], rules: { '@typescript-eslint/no-explicit-any': 'error' } },
  // Command-line scripts report on the console.
  {
    files: ['scripts/**/*.mjs'],
    languageOptions: { globals: { console: 'readonly', process: 'readonly', Buffer: 'readonly', URL: 'readonly' } },
    rules: { 'no-console': 'off' },
  },
]);
