import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

// The colour tokens of theme/global.css: light in :root, dark under
// prefers-color-scheme. Every token exists in both schemes (UX-1).
function tokens(scheme: 'light' | 'dark'): Record<string, string> {
  const css = readFileSync(join(__dirname, 'global.css'), 'utf8');
  const start =
    scheme === 'light'
      ? css.indexOf(':root {')
      : css.indexOf(':root {', css.indexOf('@media (prefers-color-scheme: dark) {'));
  const body = css.slice(start, css.indexOf('}', start));
  return Object.fromEntries([...body.matchAll(/--([a-z-]+):\s*([^;]+);/g)].map((m) => [m[1], m[2]]));
}

describe('theme (UX-1)', () => {
  it('defines every token in both colour schemes', () => {
    expect(Object.keys(tokens('dark')).sort()).toEqual(Object.keys(tokens('light')).sort());
    expect(Object.keys(tokens('light'))).toEqual(
      expect.arrayContaining(['background', 'foreground', 'primary', 'destructive']),
    );
  });

  it('switches with the colour scheme of the system, without script', () => {
    const css = readFileSync(join(__dirname, 'global.css'), 'utf8');
    expect(css).toContain('@custom-variant dark (@media (prefers-color-scheme: dark));');
    expect(tokens('dark').background).not.toBe(tokens('light').background);
  });

  it('is the only style sheet of the app, hence the only place of colour tokens (rule tech-react.md)', () => {
    const root = join(__dirname, '..');
    const sheets = ['app', 'features', 'lib', 'theme', 'ui'].flatMap((dir) =>
      (readdirSync(join(root, dir), { recursive: true }) as string[])
        .filter((file) => file.endsWith('.css'))
        .map((file) => `${dir}/${file}`),
    );
    expect(sheets).toEqual(['theme/global.css']);
  });
});
