import { readFileSync } from 'fs';
import { join } from 'path';

import { NAV_THEME, THEME } from '.';

// The navigation theme repeats tokens of theme/global.css: both stay in step.
function cssVariables(block: 'light' | 'dark'): Record<string, string> {
  const css = readFileSync(join(__dirname, 'global.css'), 'utf8');
  const selector = block === 'light' ? ':root {' : '.dark:root {';
  const body = css.slice(css.indexOf(selector), css.indexOf('}', css.indexOf(selector)));
  return Object.fromEntries([...body.matchAll(/--([a-z-]+):\s*([^;]+);/g)].map((m) => [m[1], m[2]]));
}

describe('theme (UX-1)', () => {
  it.each(['light', 'dark'] as const)('%s navigation colours are the CSS tokens', (scheme) => {
    const vars = cssVariables(scheme);
    for (const [name, value] of Object.entries(THEME[scheme])) {
      const cssName = name.replace(/[A-Z]/g, (c) => `-${c.toLowerCase()}`);
      expect(`hsl(${vars[cssName]})`).toBe(value);
    }
    expect(NAV_THEME[scheme].colors.background).toBe(THEME[scheme].background);
  });

  it('defines every token in both colour schemes', () => {
    expect(Object.keys(cssVariables('dark')).sort()).toEqual(
      Object.keys(cssVariables('light'))
        .filter((k) => k !== 'radius')
        .sort(),
    );
  });
});
