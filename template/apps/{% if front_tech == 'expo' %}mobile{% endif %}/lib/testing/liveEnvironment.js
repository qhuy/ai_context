// Environment of the native scenario (jest.e2e.config.js): the native test
// environment of Expo, with the network of Node kept aside for lib/testing/liveSetup.ts
// (the React Native setup replaces fetch with a mock).
const NativeEnvironment = require('jest-expo/src/preset/nativeEnvironment');

module.exports = class LiveEnvironment extends NativeEnvironment {
  constructor(config, context) {
    super(config, context);
    this.global.__nodeNetwork = { fetch, Request, Response, Headers };
  }
};
