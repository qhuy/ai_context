import { getLocales } from 'expo-localization';
import { createInstance, type i18n, type Resource } from 'i18next';
import { initReactI18next } from 'react-i18next';

import { commonTexts } from './common';

export const LANGUAGES = ['fr', 'en'] as const;
export type Language = (typeof LANGUAGES)[number];

// Texts of one namespace (a feature, or `common`) in every language.
export type Texts = Record<Language, Record<string, unknown>>;

// Language of the device when the app supports it, otherwise English.
export function deviceLanguage(): Language {
  const code = getLocales()[0]?.languageCode;
  return LANGUAGES.find((language) => language === code) ?? 'en';
}

// A new i18next instance (no global one), with the common texts and the texts of
// each feature, wired by the root layout.
export function createI18n(namespaces: Record<string, Texts>, language: Language = deviceLanguage()): i18n {
  const resources: Resource = {};
  for (const lang of LANGUAGES) {
    resources[lang] = { common: commonTexts[lang] };
    for (const [ns, texts] of Object.entries(namespaces)) resources[lang][ns] = texts[lang];
  }
  const instance = createInstance({
    resources,
    lng: language,
    fallbackLng: 'en',
    defaultNS: 'common',
    interpolation: { escapeValue: false },
    initAsync: false,
  });
  void instance.use(initReactI18next).init();
  return instance;
}
