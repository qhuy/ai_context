import { DarkTheme, DefaultTheme, type Theme } from 'expo-router/react-navigation';

export type ColorScheme = 'light' | 'dark';

// Colour tokens of the navigation (header, background) for each colour scheme:
// the same values as theme/global.css, which styles every component.
export const THEME = {
  light: {
    background: 'hsl(0 0% 100%)',
    foreground: 'hsl(0 0% 3.9%)',
    card: 'hsl(0 0% 100%)',
    border: 'hsl(0 0% 89.8%)',
    primary: 'hsl(0 0% 9%)',
    destructive: 'hsl(0 72% 45%)',
  },
  dark: {
    background: 'hsl(0 0% 3.9%)',
    foreground: 'hsl(0 0% 98%)',
    card: 'hsl(0 0% 3.9%)',
    border: 'hsl(0 0% 14.9%)',
    primary: 'hsl(0 0% 98%)',
    destructive: 'hsl(0 75% 65%)',
  },
} as const satisfies Record<ColorScheme, Record<string, string>>;

export const NAV_THEME: Record<ColorScheme, Theme> = {
  light: {
    ...DefaultTheme,
    colors: {
      background: THEME.light.background,
      border: THEME.light.border,
      card: THEME.light.card,
      notification: THEME.light.destructive,
      primary: THEME.light.primary,
      text: THEME.light.foreground,
    },
  },
  dark: {
    ...DarkTheme,
    colors: {
      background: THEME.dark.background,
      border: THEME.dark.border,
      card: THEME.dark.card,
      notification: THEME.dark.destructive,
      primary: THEME.dark.primary,
      text: THEME.dark.foreground,
    },
  },
};

// Minimum size of a touch target, in points (rule tech-expo.md, UX-2).
export const MIN_TOUCH_TARGET = 44;
