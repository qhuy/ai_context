// @ts-expect-error -- a command-line script, without type declarations
import { policy, problem, withPolicy } from './csp.mjs';

const page = (scripts: string) =>
  `<!DOCTYPE html><html lang="en"><head><meta charSet="utf-8"/><script src="/_next/static/chunks/a.js" async=""></script>${scripts}</head><body></body></html>`;

describe('Content-Security-Policy of the static export (ASVS V14.4.3)', () => {
  it('allows the files of the app and, by their hash, the inline scripts of the page only', () => {
    const html = withPolicy(page('<script>self.x=1</script>'), 'https://api.example.com');
    const csp = /content="([^"]*)"/.exec(html)?.[1] ?? '';
    expect(csp).toContain("script-src 'self' 'sha256-");
    expect(csp).not.toContain('unsafe-inline');
    expect(csp).not.toContain('unsafe-eval');
    expect(csp).toContain("connect-src 'self' https://api.example.com");
    expect(csp).toContain("object-src 'none'");
    expect(csp).toContain("base-uri 'none'");
    expect(problem(html)).toBeNull();
  });

  it('puts the policy before every script of the page', () => {
    const html = withPolicy(page('<script>self.x=1</script>'), 'https://api.example.com');
    expect(html.indexOf('Content-Security-Policy')).toBeLessThan(html.indexOf('<script'));
  });

  it('refuses a page without policy, or with an inline script the policy does not list', () => {
    expect(problem(page('<script>self.x=1</script>'))).toBe('no Content-Security-Policy');
    const html = withPolicy(page('<script>self.x=1</script>'), 'https://api.example.com');
    expect(problem(html.replace('self.x=1', 'self.x=2'))).toMatch(/without their hash/);
  });

  it('gives the same policy for the same page (reproducible build)', () => {
    expect(policy(page('<script>a()</script>'), 'https://b')).toBe(policy(page('<script>a()</script>'), 'https://b'));
  });

  it('never adds a second policy', () => {
    const html = withPolicy(page(''), 'https://api.example.com');
    expect(() => withPolicy(html, 'https://api.example.com')).toThrow(/already/);
  });
});
