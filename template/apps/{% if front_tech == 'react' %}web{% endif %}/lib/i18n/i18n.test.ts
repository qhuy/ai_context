/// <reference types="vite/client" />
import { commonTexts } from './common';
import { browserLanguage, createI18n, type Texts } from '.';

// The texts of every feature, found on disk: a feature added by copying the example is
// checked without being listed here (R1-10).
const features = Object.entries(
  import.meta.glob<Record<string, Texts>>('../../features/*/i18n.ts', { eager: true }),
).map(([path, module]) => [path.split('/')[3] ?? path, Object.values(module)[0] as Texts] as const);

function keys(value: unknown, prefix = ''): string[] {
  if (typeof value !== 'object' || value === null) return [prefix];
  return Object.entries(value).flatMap(([k, v]) => keys(v, prefix ? `${prefix}.${k}` : k));
}

describe('translations (UX-1)', () => {
  it('finds the texts of every feature', () => {
    expect(features.map(([name]) => name)).toContain('account');
  });

  it.each([['common', commonTexts] as const, ...features])(
    '%s has the same keys in French and English, none empty',
    (_, texts) => {
      expect(keys(texts.fr).sort()).toEqual(keys(texts.en).sort());
      for (const lang of ['fr', 'en'] as const) {
        for (const key of keys(texts[lang])) {
          const value = key.split('.').reduce<unknown>((v, k) => (v as Record<string, unknown>)[k], texts[lang]);
          expect(typeof value === 'string' && value.trim().length > 0).toBe(true);
        }
      }
    },
  );

  it('translates in the chosen language with English as fallback', () => {
    const account = Object.fromEntries(features)['account'] as Texts;
    const fr = createI18n({ account }, 'fr');
    expect(fr.t('signIn.action', { ns: 'account' })).toBe('Se connecter');
    expect(createI18n({ account }, 'en').t('signIn.action', { ns: 'account' })).toBe('Sign in');
    expect(fr.t('retry')).toBe('Réessayer');
  });

  it('uses the first supported language of the browser, otherwise English', () => {
    expect(browserLanguage(['fr-FR', 'en-US'])).toBe('fr');
    expect(browserLanguage(['de-DE', 'en-GB'])).toBe('en');
    expect(browserLanguage(['de-DE'])).toBe('en');
    expect(browserLanguage([])).toBe('en');
  });
});
