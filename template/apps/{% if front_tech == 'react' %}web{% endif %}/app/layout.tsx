import '@/theme/global.css';

import type { Metadata, Viewport } from 'next';
import type { ReactNode } from 'react';

import { AppProviders } from './providers';

// Root of every page. The pages are built once (static export) in English; the
// language of the browser and the colour scheme of the system apply in the page.
export const metadata: Metadata = {
  title: 'App',
  referrer: 'strict-origin-when-cross-origin',
  robots: { index: false, follow: false },
};

export const viewport: Viewport = {
  width: 'device-width',
  initialScale: 1,
  colorScheme: 'light dark',
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en">
      <body>
        <AppProviders>{children}</AppProviders>
      </body>
    </html>
  );
}
