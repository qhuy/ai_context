// jsdom (the browser of the web tests) without the Fetch API: the classes of
// Node are handed to it, as a browser has them.
const JSDOMEnvironment = require('jest-environment-jsdom').TestEnvironment;

module.exports = class WebEnvironment extends JSDOMEnvironment {
  constructor(config, context) {
    super(config, context);
    for (const name of ['fetch', 'Request', 'Response', 'Headers', 'FormData', 'AbortController', 'AbortSignal']) {
      this.global[name] = globalThis[name];
    }
  }
};
