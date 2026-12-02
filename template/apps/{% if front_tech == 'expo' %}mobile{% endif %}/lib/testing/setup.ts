// Every test starts without a mocked network: a test that needs one installs it.
afterEach(() => {
  jest.restoreAllMocks();
});
