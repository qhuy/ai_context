import type { NextConfig } from 'next';

// Next.js App Router built as a static export (rule tech-react.md, front.md of the
// project): HTML, CSS and JavaScript files that any static host serves; no Node
// server in production, no server code that could see a session. The session
// belongs to the back (HttpOnly cookie), the pages read it through its API.
//
// PUBLIC_BASE_URL, the address of the back (.env, or .env.example), is the only
// value the app needs. It is public: embedded in the JavaScript as APP_API_URL and
// checked by lib/config (https, except towards this machine) when the pages are built.
// Never put a secret in `env`: everything listed there is readable by anyone.
const BUILD_ID = 'starter';

const nextConfig: NextConfig = {
  output: 'export',
  trailingSlash: true,
  reactStrictMode: true,
  // Same files from the same sources (MNT-2): the build id does not change between builds.
  generateBuildId: () => BUILD_ID,
  productionBrowserSourceMaps: false,
  // A static export has no image server: images are served as they are, with their size declared.
  images: { unoptimized: true },
  env: { APP_API_URL: process.env.PUBLIC_BASE_URL ?? '' },
  turbopack: {
    root: import.meta.dirname,
    rules: { '*.css': { loaders: ['@tailwindcss/turbopack'], as: '*.css' } },
  },
};

export default nextConfig;
