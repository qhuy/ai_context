// Unit and component tests (Jest + React Native Testing Library), once for the
// native platform (session.native.ts) and once for the web (session.web.ts).
// Coverage >= 80 % of the lines of the session, the API client, the
// configuration, the translations and the features (QLT-2); the run fails below.
const shared = {
  moduleNameMapper: {
    '\\.css$': '<rootDir>/lib/testing/styleStub.js',
    '^@/(.*)$': '<rootDir>/$1',
    // CommonJS build: Jest does not compile the .mjs of this package.
    '^lucide-react-native/icons/(.*)$': '<rootDir>/node_modules/lucide-react-native/dist/cjs/icons/$1.js',
  },
  setupFilesAfterEnv: ['<rootDir>/lib/testing/setup.ts'],
  testPathIgnorePatterns: ['/node_modules/', '/e2e/', '/dist/'],
  // Packages shipped as untranspiled sources (JSX, ESM) are compiled like the app;
  // css-select and its dependencies (react-native-svg/css) are ESM only.
  transformIgnorePatterns: [
    '/node_modules/(?!(react-native|@react-native|@react-native-community|expo|@expo|react-navigation|@react-navigation|@rn-primitives|nativewind|react-native-css-interop|lucide-react-native|css-select|css-what|domutils|domhandler|domelementtype|dom-serializer|entities|nth-check|boolbase))',
  ],
};

module.exports = {
  projects: [
    {
      ...shared,
      displayName: 'native',
      preset: 'jest-expo/ios',
      testMatch: ['<rootDir>/**/*.test.ts?(x)'],
      testPathIgnorePatterns: [...shared.testPathIgnorePatterns, '\\.web\\.test\\.'],
    },
    {
      ...shared,
      displayName: 'web',
      preset: 'jest-expo/web',
      testEnvironment: '<rootDir>/lib/testing/webEnvironment.js',
      testMatch: ['<rootDir>/**/*.web.test.ts?(x)'],
    },
  ],
  collectCoverageFrom: [
    'lib/api/**/*.{ts,tsx}',
    'lib/auth/**/*.{ts,tsx}',
    'lib/config/**/*.{ts,tsx}',
    'lib/i18n/**/*.{ts,tsx}',
    'lib/native/**/*.{ts,tsx}',
    'lib/storage/**/*.{ts,tsx}',
    'features/**/*.{ts,tsx}',
    '!**/*.test.{ts,tsx}',
    '!**/index.ts',
  ],
  coverageReporters: ['text-summary', 'lcov'],
  // QLT-2: at least 80 % of the lines of the business logic (features) and of the
  // session (lib/auth), each on its own; the whole of the measured code as well.
  coverageThreshold: { global: { lines: 80 }, './features/': { lines: 80 }, './lib/auth/': { lines: 80 } },
};
