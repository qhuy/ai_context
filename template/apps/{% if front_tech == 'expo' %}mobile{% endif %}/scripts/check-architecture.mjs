// Static checks of the rules of .ai/rules/tech-expo.md that a linter does not
// know (ARC-2, ARC-3, PRF-4, UX-1, rule « Sécurité »). Run by `make lint`; exits
// 1 and lists every violation. Test files and lib/testing are not checked.
//
//   node scripts/check-architecture.mjs [root]
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join, relative, sep } from 'node:path';
import ts from 'typescript';

const root = process.argv[2] ?? process.cwd();
const SOURCE_DIRS = ['app', 'features', 'ui', 'lib', 'theme'];
const MAX_COMPONENT_LINES = 200;

function walk(dir) {
  let out = [];
  for (const name of readdirSync(dir)) {
    const path = join(dir, name);
    if (statSync(path).isDirectory()) out = out.concat(walk(path));
    else if (/\.(ts|tsx)$/.test(name)) out.push(path);
  }
  return out;
}

const files = SOURCE_DIRS.flatMap((d) => {
  try {
    return walk(join(root, d));
  } catch {
    return [];
  }
})
  .map((abs) => ({ abs, rel: relative(root, abs).split(sep).join('/') }))
  .filter(({ rel }) => !/\.test\.tsx?$/.test(rel) && !rel.startsWith('lib/testing/'));

// Resolves an import to a project path (`features/notes/api`), or null for a package.
function target(spec, rel) {
  if (spec.startsWith('@/')) return spec.slice(2);
  if (spec.startsWith('.')) {
    const parts = rel.split('/').slice(0, -1);
    for (const p of spec.split('/')) {
      if (p === '..') parts.pop();
      else if (p !== '.') parts.push(p);
    }
    return parts.join('/');
  }
  return null;
}

const layer = (path) => {
  const [top, second] = path.split('/');
  if (top === 'features' || top === 'ui' || top === 'lib') return `${top}/${second ?? ''}`;
  return top;
};

const violations = [];
const report = (rel, node, sf, rule) => {
  const line = node ? sf.getLineAndCharacterOfPosition(node.getStart(sf)).line + 1 : 1;
  violations.push(`${rel}:${line}: ${rule}`);
};

const UI_FORBIDDEN_PACKAGES = [
  '@tanstack/react-query',
  'react-hook-form',
  'zod',
  'i18next',
  'react-i18next',
  'openapi-fetch',
  'expo-router',
];
const STORAGE_PACKAGES = ['@react-native-async-storage/async-storage', 'react-native-mmkv'];
const FORBIDDEN_PACKAGES = {
  'react-native-webview': 'embedded web view: sign-in and pages open in the system browser (MASVS-PLATFORM-2)',
};
// Elements that load a plugin or another page inside the app (web target): none.
const EMBEDDED = new Set(['object', 'embed', 'applet', 'iframe', 'frame']);
// Methods that change an array, a Map or a Set in place.
const MUTATORS = new Set([
  'push',
  'pop',
  'shift',
  'unshift',
  'splice',
  'sort',
  'reverse',
  'fill',
  'copyWithin',
  'set',
  'add',
  'delete',
  'clear',
]);
const COLOR = /#[0-9a-fA-F]{3,8}\b|\b(rgba?|hsla?)\(/;

for (const { abs, rel } of files) {
  const text = readFileSync(abs, 'utf8');
  const sf = ts.createSourceFile(
    rel,
    text,
    ts.ScriptTarget.Latest,
    true,
    rel.endsWith('x') ? ts.ScriptKind.TSX : ts.ScriptKind.TS,
  );
  const from = layer(rel);
  const isUi = rel.startsWith('ui/');
  const isRoute = rel.startsWith('app/');
  const isRootLayout = rel === 'app/_layout.tsx';

  if (rel.endsWith('.tsx') && !rel.startsWith('ui/primitives/') && text.split('\n').length > MAX_COMPONENT_LINES) {
    report(rel, null, sf, `component longer than ${MAX_COMPONENT_LINES} lines: split it (rule « Maintenabilité »)`);
  }

  const checkImport = (spec, node) => {
    if (spec.startsWith('../../')) report(rel, node, sf, `deep relative import "${spec}": use @/`);
    if (STORAGE_PACKAGES.includes(spec))
      report(rel, node, sf, `${spec} is forbidden: tokens and personal data go to lib/storage (expo-secure-store)`);
    // A type import costs nothing; a value import from the root embeds every icon.
    if (spec === 'lucide-react-native' && !(ts.isImportDeclaration(node) && node.importClause?.isTypeOnly)) {
      report(rel, node, sf, "every icon imported: import one from 'lucide-react-native/icons/<name>' (PRF-4)");
    }
    if (FORBIDDEN_PACKAGES[spec]) report(rel, node, sf, `${spec}: ${FORBIDDEN_PACKAGES[spec]}`);
    // The HTTP client is built once, with the session (lib/api, lib/auth): a route or
    // a feature that builds its own would bypass the session and its checks.
    if (spec === 'openapi-fetch' && !/^lib\/(api|auth)\//.test(rel)) {
      const where = isRoute ? 'no network nor token in app/' : 'requests go through the client of lib/api';
      report(rel, node, sf, `openapi-fetch outside lib/api and lib/auth: ${where}`);
    }
    if (spec === 'expo-secure-store' && !rel.startsWith('lib/storage/'))
      report(rel, node, sf, 'expo-secure-store outside lib/storage');
    if ((spec === 'expo-auth-session' || spec === 'expo-web-browser') && !/^lib\/(auth|native)\//.test(rel)) {
      report(rel, node, sf, `${spec} outside lib/auth and lib/native: one module carries the protocol`);
    }
    if (isUi && UI_FORBIDDEN_PACKAGES.includes(spec))
      report(rel, node, sf, `ui/ imports ${spec}: a generic component gets its data and texts by props`);
    if (isUi && spec.startsWith('@api-client/')) report(rel, node, sf, 'ui/ imports the API client');
    const to = target(spec, rel);
    if (!to) return;
    const dest = layer(to);
    if (from.startsWith('features/') && dest.startsWith('features/') && dest !== from) {
      report(
        rel,
        node,
        sf,
        `${from} imports ${dest}: a feature never imports another one (move the brick to ui/ or lib/)`,
      );
    }
    if (isUi && !dest.startsWith('ui/') && dest !== 'theme')
      report(rel, node, sf, `ui/ imports ${to}: ui/ depends on ui/ and theme/ only`);
    if (from.startsWith('lib/') && (dest.startsWith('features/') || dest === 'app' || dest.startsWith('ui/'))) {
      report(rel, node, sf, `lib/ imports ${to}: lib/ never depends on app/, features/ or ui/`);
    }
    if (from === 'theme' && dest !== 'theme') report(rel, node, sf, `theme/ imports ${to}`);
    if (dest === 'app') report(rel, node, sf, `imports the route ${to}: nothing depends on app/`);
    if (dest === 'lib/storage' && from !== 'lib/auth' && from !== 'lib/storage')
      report(rel, node, sf, 'lib/storage used outside lib/auth');
    if (isRoute && !isRootLayout && /^lib\/(api|auth|storage|native)/.test(to)) {
      report(rel, node, sf, `route imports ${to}: screens call the hooks of a feature, no network nor token in app/`);
    }
  };

  // ARC-3: what this file can mutate at module level, its own constants and its imports.
  const shared = new Set();
  for (const statement of sf.statements) {
    if (ts.isVariableStatement(statement)) {
      for (const d of statement.declarationList.declarations) if (ts.isIdentifier(d.name)) shared.add(d.name.text);
    }
    const clause = ts.isImportDeclaration(statement) ? statement.importClause : undefined;
    if (clause?.name) shared.add(clause.name.text);
    if (clause?.namedBindings && ts.isNamedImports(clause.namedBindings)) {
      for (const e of clause.namedBindings.elements) shared.add(e.name.text);
    }
  }
  const base = (node) => {
    let n = node;
    while (ts.isPropertyAccessExpression(n) || ts.isElementAccessExpression(n)) n = n.expression;
    return n !== node && ts.isIdentifier(n) && shared.has(n.text) ? n.text : null;
  };
  const mutation = (node, name) =>
    report(rel, node, sf, `mutates the module-level value ${name}: mutable global state is forbidden (ARC-3)`);

  const visit = (node, depth) => {
    if (
      (ts.isImportDeclaration(node) || ts.isExportDeclaration(node)) &&
      node.moduleSpecifier &&
      ts.isStringLiteral(node.moduleSpecifier)
    ) {
      checkImport(node.moduleSpecifier.text, node);
      if (ts.isImportDeclaration(node) && node.moduleSpecifier.text === 'react-native') {
        const names = node.importClause?.namedBindings;
        if (
          names &&
          ts.isNamedImports(names) &&
          names.elements.some((e) => (e.propertyName ?? e.name).text === 'Image')
        ) {
          report(rel, node, sf, 'Image of react-native: use expo-image with known dimensions (PRF-4)');
        }
      }
    }
    if (ts.isCallExpression(node)) {
      const callee = node.expression;
      if (
        (callee.kind === ts.SyntaxKind.ImportKeyword || (ts.isIdentifier(callee) && callee.text === 'require')) &&
        node.arguments[0] &&
        ts.isStringLiteral(node.arguments[0])
      ) {
        checkImport(node.arguments[0].text, node);
      }
      if (ts.isIdentifier(callee) && callee.text === 'fetch' && !/^lib\/(api|auth)\//.test(rel)) {
        report(rel, node, sf, 'fetch() outside lib/api and lib/auth: requests go through the generated client');
      }
    }
    if (ts.isIdentifier(node) && ['localStorage', 'sessionStorage', 'indexedDB', 'AsyncStorage'].includes(node.text)) {
      report(rel, node, sf, `${node.text}: no token nor personal datum in browser or device storage`);
    }
    // ARC-3: no mutable module state, no write to the global object.
    if (depth === 1 && ts.isVariableStatement(node) && !(node.declarationList.flags & ts.NodeFlags.Const)) {
      report(
        rel,
        node,
        sf,
        'module-level let/var: mutable global state is forbidden (ARC-3), build it in app/_layout.tsx',
      );
    }
    if (
      ts.isBinaryExpression(node) &&
      node.operatorToken.kind === ts.SyntaxKind.EqualsToken &&
      ts.isPropertyAccessExpression(node.left)
    ) {
      const obj = node.left.expression;
      if (ts.isIdentifier(obj) && ['globalThis', 'global', 'window'].includes(obj.text)) {
        report(
          rel,
          node,
          sf,
          `assignment to ${obj.text}.${node.left.name.text}: mutable global state is forbidden (ARC-3)`,
        );
      }
    }
    if (
      ts.isBinaryExpression(node) &&
      node.operatorToken.kind >= ts.SyntaxKind.FirstAssignment &&
      node.operatorToken.kind <= ts.SyntaxKind.LastAssignment
    ) {
      const name = base(node.left);
      if (name) mutation(node, name);
    }
    if (
      (ts.isPrefixUnaryExpression(node) || ts.isPostfixUnaryExpression(node)) &&
      [ts.SyntaxKind.PlusPlusToken, ts.SyntaxKind.MinusMinusToken].includes(node.operator)
    ) {
      const name = base(node.operand);
      if (name) mutation(node, name);
    }
    if (ts.isDeleteExpression(node) && base(node.expression)) mutation(node, base(node.expression));
    if (
      ts.isCallExpression(node) &&
      ts.isPropertyAccessExpression(node.expression) &&
      MUTATORS.has(node.expression.name.text)
    ) {
      const target = node.expression.expression;
      const name = ts.isIdentifier(target) && shared.has(target.text) ? target.text : base(target);
      if (name) mutation(node, name);
    }
    if (ts.isStringLiteralLike(node) && from !== 'theme' && COLOR.test(node.text)) {
      report(rel, node, sf, `colour written in the code ("${node.text.slice(0, 30)}"): use a token of theme/`);
    }
    if (ts.isJsxAttribute(node) && node.name.getText(sf) === 'dangerouslySetInnerHTML') {
      report(rel, node, sf, 'dangerouslySetInnerHTML: text is rendered escaped, never as HTML (ASVS V5.3.3)');
    }
    if (
      (ts.isJsxSelfClosingElement(node) || ts.isJsxOpeningElement(node)) &&
      ts.isIdentifier(node.tagName) &&
      EMBEDDED.has(node.tagName.text)
    ) {
      report(rel, node, sf, `<${node.tagName.text}>: no plugin nor embedded page in the app (ASVS V1.14.6)`);
    }
    if (ts.isJsxText(node) && node.text.trim() !== '' && !rel.startsWith('ui/primitives/')) {
      report(rel, node, sf, `text written in JSX ("${node.text.trim().slice(0, 30)}"): use a translation key`);
    }
    if (
      ts.isJsxElement(node) &&
      ts.isIdentifier(node.openingElement.tagName) &&
      node.openingElement.tagName.text === 'ScrollView'
    ) {
      const inner = node.getText(sf);
      if (/\.map\(/.test(inner)) report(rel, node, sf, 'ScrollView + map: use FlatList (PRF-4)');
    }
    if (
      (ts.isJsxSelfClosingElement(node) || ts.isJsxOpeningElement(node)) &&
      ts.isIdentifier(node.tagName) &&
      node.tagName.text === 'Image'
    ) {
      const attrs = node.attributes.properties.filter(ts.isJsxAttribute).map((a) => a.name.getText(sf));
      const style = node.attributes.properties.find((a) => ts.isJsxAttribute(a) && a.name.getText(sf) === 'style');
      const sized =
        (attrs.includes('width') && attrs.includes('height')) ||
        (style && /width/.test(style.getText(sf)) && /height/.test(style.getText(sf)));
      if (!sized) report(rel, node, sf, 'Image without width and height: images are sized (PRF-4)');
    }
    ts.forEachChild(node, (child) => visit(child, depth + 1));
  };
  ts.forEachChild(sf, (child) => visit(child, 1));
}

if (violations.length) {
  console.error(`check-architecture: ${violations.length} violation(s)\n${violations.map((v) => `  ${v}`).join('\n')}`);
  process.exit(1);
}
console.log(
  `check-architecture: ${files.length} files, boundaries, globals, colours, texts, lists and images respected`,
);
