// Native scenario of `make e2e` (e2e/native.live.test.ts): the session module of
// iOS and Android against the running back and identity provider.
const base = require('./jest.config.js').projects[0];

module.exports = {
  ...base,
  displayName: 'native-e2e',
  testEnvironment: '<rootDir>/lib/testing/liveEnvironment.js',
  setupFilesAfterEnv: [...base.setupFilesAfterEnv, '<rootDir>/lib/testing/liveSetup.ts'],
  testMatch: ['<rootDir>/e2e/**/*.live.test.ts'],
  testPathIgnorePatterns: ['/node_modules/'],
  testTimeout: 60_000,
};
