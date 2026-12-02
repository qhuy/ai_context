import { createInstance, type i18n, type Resource } from 'i18next';
import { initReactI18next } from 'react-i18next';

import { commonTexts } from './common';

export const LANGUAGES = ['fr', 'en'] as const;
export type Language = (typeof LANGUAGES)[number];

// Texts of one namespace (a feature, or `common`) in every language.
export type Texts = Record<Language, Record<string, unknown>>;

// Language of the browser when the app supports it, otherwise English. The static
// pages are built in English, then the browser language applies on start.
export function browserLanguage(languages: readonly string[] = globalThis.navigator?.languages ?? []): Language {
  for (const tag of languages) {
    const code = tag.toLowerCase().split('-')[0];
    const found = LANGUAGES.find((language) => language === code);
    if (found) return found;
  }
  return 'en';
}

// A new i18next instance (no global one), with the common texts and the texts of
// each feature, wired by app/providers.tsx.
export function createI18n(namespaces: Record<string, Texts>, language: Language = 'en'): i18n {
  const resources: Resource = {};
  for (const lang of LANGUAGES) {
    resources[lang] = { common: commonTexts[lang] };
    for (const [ns, texts] of Object.entries(namespaces)) resources[lang][ns] = texts[lang];
  }
  const instance = createInstance({
    resources,
    lng: language,
    fallbackLng: 'en',
    supportedLngs: [...LANGUAGES],
    defaultNS: 'common',
    interpolation: { escapeValue: false },
    initAsync: false,
  });
  void instance.use(initReactI18next).init();
  return instance;
}
