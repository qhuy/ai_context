import { accountTexts } from '@/features/account/i18n';
// example:begin
import { notesTexts } from '@/features/notes/i18n';
// example:end

import { commonTexts } from './common';
import { createI18n, deviceLanguage } from '.';

function keys(value: unknown, prefix = ''): string[] {
  if (typeof value !== 'object' || value === null) return [prefix];
  return Object.entries(value).flatMap(([k, v]) => keys(v, prefix ? `${prefix}.${k}` : k));
}

describe('translations (UX-1)', () => {
  it.each([
    ['common', commonTexts],
    ['account', accountTexts],
    // example:begin
    ['notes', notesTexts],
    // example:end
  ])('%s has the same keys in French and English, none empty', (_, texts) => {
    expect(keys(texts.fr).sort()).toEqual(keys(texts.en).sort());
    for (const lang of ['fr', 'en'] as const) {
      for (const key of keys(texts[lang])) {
        const value = key.split('.').reduce<unknown>((v, k) => (v as Record<string, unknown>)[k], texts[lang]);
        expect(typeof value === 'string' && value.trim().length > 0).toBe(true);
      }
    }
  });

  it('translates in the chosen language with English as fallback', () => {
    const fr = createI18n({ account: accountTexts }, 'fr');
    expect(fr.t('signIn.action', { ns: 'account' })).toBe('Se connecter');
    expect(createI18n({ account: accountTexts }, 'en').t('signIn.action', { ns: 'account' })).toBe('Sign in');
    expect(fr.t('retry')).toBe('Réessayer');
  });

  it('uses the language of the device when supported, otherwise English', () => {
    expect(['fr', 'en']).toContain(deviceLanguage());
  });
});
