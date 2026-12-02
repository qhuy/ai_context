// Content-Security-Policy of the static export (rule tech-react.md « Sécurité »,
// ASVS V14.4.3), run by scripts/build.mjs on every build: each page of out/ gets,
// right after its charset, a meta element that allows the scripts of the app only
// (its own files, and by their SHA-256 the inline scripts Next.js wrote in this very
// page), styles and images of the app, and requests to the app and to the back
// (PUBLIC_BASE_URL) only. What a meta element cannot carry (frame-ancestors,
// reporting) belongs to the headers of the hosting (README, « Déployer »).
//
//   node scripts/csp.mjs <out> <origin of the back>  add the policy to every page
//   node scripts/csp.mjs <out> --check               every page has its policy, and it
//                                                    lists every inline script of the page
import { createHash } from 'node:crypto';
import { readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const CHARSET = '<meta charSet="utf-8"/>';
const META = /<meta http-equiv="Content-Security-Policy" content="([^"]*)"\/>/;

export function inlineScripts(html) {
  return [...html.matchAll(/<script(?![^>]*\ssrc=)[^>]*>([\s\S]*?)<\/script>/g)].map((m) => m[1] ?? '');
}

const hash = (script) => `'sha256-${createHash('sha256').update(script, 'utf8').digest('base64')}'`;

export function policy(html, origin) {
  const scripts = [...new Set(inlineScripts(html).map(hash))];
  return [
    "default-src 'self'",
    `script-src 'self' ${scripts.join(' ')}`.trim(),
    "style-src 'self'",
    "img-src 'self' data:",
    "font-src 'self'",
    `connect-src 'self' ${origin}`,
    "object-src 'none'",
    "base-uri 'none'",
    "form-action 'none'",
  ].join('; ');
}

export function withPolicy(html, origin) {
  if (META.test(html)) throw new Error('the page already has a Content-Security-Policy');
  if (!html.includes(CHARSET)) throw new Error(`no ${CHARSET} to put the policy after`);
  const meta = `<meta http-equiv="Content-Security-Policy" content="${policy(html, origin)}"/>`;
  return html.replace(CHARSET, `${CHARSET}${meta}`);
}

// Why a page is not protected, or null when it is.
export function problem(html) {
  const found = META.exec(html);
  if (!found) return 'no Content-Security-Policy';
  if (html.indexOf(found[0]) > html.search(/<script[\s>]/)) return 'the policy comes after a script';
  const allowed = found[1];
  const missing = inlineScripts(html).filter((script) => !allowed.includes(hash(script)));
  return missing.length ? `${missing.length} inline script(s) without their hash in the policy` : null;
}

function pages(dir) {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    if (statSync(path).isDirectory()) return pages(path);
    return name.endsWith('.html') ? [path] : [];
  });
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const [out = 'out', arg] = process.argv.slice(2);
  if (arg === '--check') {
    const failures = pages(out)
      .map((page) => [page, problem(readFileSync(page, 'utf8'))])
      .filter(([, why]) => why);
    if (failures.length) {
      console.error(`csp: ${failures.map(([page, why]) => `${page}: ${why}`).join('\n  ')}`);
      process.exit(1);
    }
    console.log(`csp: ${pages(out).length} pages, each with its Content-Security-Policy`);
  } else {
    const origin = new URL(arg ?? '').origin;
    for (const page of pages(out)) writeFileSync(page, withPolicy(readFileSync(page, 'utf8'), origin));
  }
}
