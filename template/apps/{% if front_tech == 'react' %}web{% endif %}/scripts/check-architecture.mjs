// Static checks of the rules of .ai/rules/tech-react.md that a linter does not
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
// The single entry point (ARC-3): the only file that builds the dependencies.
const ENTRY = 'app/providers.tsx';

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
// `.` and `..` are resolved in both forms: `@/features/notes/../account/api` is
// `features/account/api`.
function target(spec, rel) {
  let parts;
  let rest;
  if (spec.startsWith('@/')) [parts, rest] = [[], spec.slice(2)];
  else if (spec.startsWith('.')) [parts, rest] = [rel.split('/').slice(0, -1), spec];
  else return null;
  for (const p of rest.split('/')) {
    if (p === '..') parts.pop();
    else if (p !== '.' && p !== '') parts.push(p);
  }
  return parts.join('/');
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

// A generic component gets its data, texts and navigation by props.
const UI_FORBIDDEN_PACKAGES = [
  '@tanstack/react-query',
  'react-hook-form',
  'zod',
  'i18next',
  'react-i18next',
  'openapi-fetch',
  'next/navigation',
  'next/router',
];
// Heavy third-party UI libraries: only through ui/adapters/<lib>/ (rule « Modularité »).
const HEAVY_UI = /^(@mui\/|@material-ui\/|antd$|antd\/|@mantine\/|@progress\/kendo|@chakra-ui\/)/;
// Builders of the dependencies, by the module that defines them: only that module and
// the entry point reach them.
const BUILDERS = { createSession: 'lib/auth/', createApiClient: 'lib/api/', createI18n: 'lib/i18n/' };
// Elements that load a plugin or another page inside the app: none.
const EMBEDDED = new Set(['object', 'embed', 'applet', 'iframe', 'frame']);
// Elements of a list: their children come from a virtualiser, never from a whole array.
const LISTS = new Set(['ul', 'ol', 'tbody', 'table', 'dl']);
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
const COLOR = /#[0-9a-fA-F]{3,8}\b|\b(rgba?|hsla?|oklch|oklab|lab|lch|hwb)\(/;
const PALETTE =
  /\b(bg|text|border|ring|fill|stroke|from|via|to|outline|decoration|shadow|accent|caret|divide)-(red|orange|amber|yellow|lime|green|emerald|teal|cyan|sky|blue|indigo|violet|purple|fuchsia|pink|rose|slate|gray|zinc|neutral|stone|black|white)(-\d{2,3})?\b|\[#[0-9a-fA-F]{3,8}\]/;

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
  const isPrimitive = rel.startsWith('ui/primitives/');
  const isRoute = rel.startsWith('app/');
  const virtualised = /from ['"]@tanstack\/react-virtual['"]/.test(text);

  if (rel.endsWith('.tsx') && !isPrimitive && text.split('\n').length > MAX_COMPONENT_LINES) {
    report(rel, null, sf, `component longer than ${MAX_COMPONENT_LINES} lines: split it (rule « Maintenabilité »)`);
  }

  const checkImport = (spec, node) => {
    if (spec.startsWith('../../')) report(rel, node, sf, `deep relative import "${spec}": use @/`);
    // A namespace or default import of the icon library embeds every icon.
    if (spec === 'lucide-react' && ts.isImportDeclaration(node)) {
      const clause = node.importClause;
      if (
        clause &&
        !clause.isTypeOnly &&
        (clause.name || (clause.namedBindings && ts.isNamespaceImport(clause.namedBindings)))
      ) {
        report(rel, node, sf, "every icon imported: import each icon by name from 'lucide-react' (PRF-4)");
      }
    }
    if (HEAVY_UI.test(spec) && !rel.startsWith('ui/adapters/'))
      report(rel, node, sf, `${spec} outside ui/adapters/<lib>/: a heavy UI library goes through its adapter`);
    if ((spec === 'radix-ui' || spec.startsWith('@radix-ui/')) && !isPrimitive)
      report(rel, node, sf, `${spec} outside ui/primitives: use the shadcn/ui component of ui/primitives`);
    // The HTTP client is built once, with the session (lib/api, lib/auth): a route or
    // a feature that builds its own would bypass the session and its checks.
    if (spec === 'openapi-fetch' && !/^lib\/(api|auth)\//.test(rel)) {
      const where = isRoute ? 'no network nor token in app/' : 'requests go through the client of lib/api';
      report(rel, node, sf, `openapi-fetch outside lib/api and lib/auth: ${where}`);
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
    if (dest === 'app' && !isRoute) report(rel, node, sf, `imports the route ${to}: nothing depends on app/`);
    if (isRoute && rel !== ENTRY && /^lib\/(api|auth|config)/.test(to)) {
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
  const attribute = (node, name) =>
    node.attributes.properties.find((a) => ts.isJsxAttribute(a) && a.name.getText(sf) === name);
  const tagName = (node) => (ts.isIdentifier(node.tagName) ? node.tagName.text : node.tagName.getText(sf));

  const builderOutsideEntry = (name) => BUILDERS[name] && rel !== ENTRY && !rel.startsWith(BUILDERS[name]);
  const visit = (node, depth) => {
    if (
      (ts.isImportDeclaration(node) || ts.isExportDeclaration(node)) &&
      node.moduleSpecifier &&
      ts.isStringLiteral(node.moduleSpecifier)
    ) {
      checkImport(node.moduleSpecifier.text, node);
      // ARC-3: a builder of the dependencies, imported or re-exported under any name.
      const bindings = ts.isImportDeclaration(node) ? node.importClause?.namedBindings : node.exportClause;
      // A whole module that defines a builder (namespace import, `export *`) hands it
      // over under a name the check cannot follow: refused outside that module.
      const to = target(node.moduleSpecifier.text, rel);
      const owner = to && Object.values(BUILDERS).find((dir) => `${to}/`.startsWith(dir));
      const whole =
        (ts.isImportDeclaration(node) && bindings && ts.isNamespaceImport(bindings)) ||
        (ts.isExportDeclaration(node) && (!bindings || ts.isNamespaceExport(bindings)));
      if (owner && whole && rel !== ENTRY && !rel.startsWith(owner))
        report(
          rel,
          node,
          sf,
          `whole module ${to} imported outside ${ENTRY}: single entry point (ARC-3), import by name`,
        );
      if (bindings && (ts.isNamedImports(bindings) || ts.isNamedExports(bindings))) {
        for (const e of bindings.elements) {
          const name = (e.propertyName ?? e.name).text;
          if (builderOutsideEntry(name))
            report(rel, e, sf, `${name} imported outside ${ENTRY}: single entry point (ARC-3)`);
        }
      }
    }
    if (
      (ts.isElementAccessExpression(node) &&
        ts.isStringLiteralLike(node.argumentExpression) &&
        builderOutsideEntry(node.argumentExpression.text)) ||
      (ts.isBindingElement(node) && builderOutsideEntry((node.propertyName ?? node.name).getText(sf)))
    ) {
      report(rel, node, sf, `builder reached outside ${ENTRY}: single entry point (ARC-3)`);
    }
    if (ts.isPropertyAccessExpression(node) && builderOutsideEntry(node.name.text)) {
      report(rel, node, sf, `${node.name.text} reached outside ${ENTRY}: single entry point (ARC-3)`);
    }
    if (ts.isCallExpression(node) || ts.isNewExpression(node)) {
      const callee = node.expression;
      if (
        ts.isCallExpression(node) &&
        (callee.kind === ts.SyntaxKind.ImportKeyword || (ts.isIdentifier(callee) && callee.text === 'require')) &&
        node.arguments?.[0] &&
        ts.isStringLiteral(node.arguments[0])
      ) {
        checkImport(node.arguments[0].text, node);
      }
      if (ts.isIdentifier(callee) && callee.text === 'fetch' && !/^lib\/(api|auth)\//.test(rel)) {
        report(rel, node, sf, 'fetch() outside lib/api and lib/auth: requests go through the generated client');
      }
      // Translation keys are complete strings (rule « i18n »): never built by concatenation.
      const key = ts.isCallExpression(node) ? node.arguments?.[0] : undefined;
      if (
        ts.isIdentifier(callee) &&
        callee.text === 't' &&
        key &&
        (ts.isTemplateExpression(key) ||
          (ts.isBinaryExpression(key) && key.operatorToken.kind === ts.SyntaxKind.PlusToken))
      ) {
        report(rel, node, sf, 'translation key built by concatenation: use complete keys (rule « i18n »)');
      }
      if (ts.isIdentifier(callee) && builderOutsideEntry(callee.text)) {
        report(rel, node, sf, `${callee.text}() outside ${ENTRY}: single entry point (ARC-3)`);
      }
      if (
        ts.isNewExpression(node) &&
        ts.isIdentifier(callee) &&
        callee.text === 'QueryClient' &&
        rel !== 'lib/api/SessionCache.tsx'
      ) {
        report(rel, node, sf, 'new QueryClient() outside lib/api/SessionCache.tsx: single entry point (ARC-3)');
      }
    }
    if (ts.isIdentifier(node) && ['localStorage', 'sessionStorage', 'indexedDB'].includes(node.text)) {
      report(rel, node, sf, `${node.text}: no token nor personal datum in browser storage (AUT-6)`);
    }
    if (
      ts.isPropertyAccessExpression(node) &&
      node.name.text === 'cookie' &&
      ts.isIdentifier(node.expression) &&
      node.expression.text === 'document'
    ) {
      report(
        rel,
        node,
        sf,
        'document.cookie: the session cookie of the back is HttpOnly, never read nor written (AUT-6)',
      );
    }
    if (ts.isIdentifier(node) && node.text.startsWith('NEXT_PUBLIC_')) {
      report(
        rel,
        node,
        sf,
        `${node.text}: NEXT_PUBLIC_ variables are embedded and public; the app reads PUBLIC_BASE_URL through lib/config only`,
      );
    }
    if (
      ts.isPropertyAccessExpression(node) &&
      ts.isPropertyAccessExpression(node.expression) &&
      node.expression.getText(sf) === 'process.env' &&
      !rel.startsWith('lib/config/')
    ) {
      report(rel, node, sf, `process.env.${node.name.text} outside lib/config: the configuration is read in one place`);
    }
    // ARC-3: no mutable module state, no write to the global object.
    if (depth === 1 && ts.isVariableStatement(node) && !(node.declarationList.flags & ts.NodeFlags.Const)) {
      report(rel, node, sf, `module-level let/var: mutable global state is forbidden (ARC-3), build it in ${ENTRY}`);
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
    if (ts.isStringLiteralLike(node) && from !== 'theme') {
      if (COLOR.test(node.text))
        report(rel, node, sf, `colour written in the code ("${node.text.slice(0, 30)}"): use a token of theme/`);
      else if (PALETTE.test(node.text))
        report(rel, node, sf, `colour of the palette ("${PALETTE.exec(node.text)?.[0]}"): use a token of theme/`);
    }
    if (ts.isJsxAttribute(node) && node.name.getText(sf) === 'dangerouslySetInnerHTML') {
      report(rel, node, sf, 'dangerouslySetInnerHTML: text is rendered escaped, never as HTML (ASVS V5.3.3)');
    }
    if (ts.isJsxSelfClosingElement(node) || ts.isJsxOpeningElement(node)) {
      const tag = tagName(node);
      if (EMBEDDED.has(tag)) report(rel, node, sf, `<${tag}>: no plugin nor embedded page in the app (ASVS V1.14.6)`);
      if (tag === 'img') report(rel, node, sf, '<img>: use next/image with its width and height (PRF-4)');
      if (tag === 'Image') {
        const sized = (attribute(node, 'width') && attribute(node, 'height')) || attribute(node, 'fill');
        if (!sized) report(rel, node, sf, 'Image without width and height: images are sized (PRF-4)');
      }
      const blank = attribute(node, 'target');
      if (blank && /_blank/.test(blank.getText(sf))) {
        const relAttr = attribute(node, 'rel')?.getText(sf) ?? '';
        if (!/noopener/.test(relAttr) || !/noreferrer/.test(relAttr))
          report(rel, node, sf, 'target="_blank" without rel="noopener noreferrer" (rule « Sécurité »)');
      }
    }
    if (ts.isJsxText(node) && node.text.trim() !== '' && !isPrimitive) {
      report(rel, node, sf, `text written in JSX ("${node.text.trim().slice(0, 30)}"): use a translation key`);
    }
    if (ts.isJsxElement(node) && LISTS.has(tagName(node.openingElement)) && !virtualised) {
      const whole = node.children.some((child) => ts.isJsxExpression(child) && /\.map\(/.test(child.getText(sf)));
      if (whole)
        report(
          rel,
          node,
          sf,
          'list rendered whole (.map): a list of data is virtualised (@tanstack/react-virtual, PRF-4)',
        );
    }
    ts.forEachChild(node, (child) => visit(child, depth + 1));
  };
  ts.forEachChild(sf, (child) => visit(child, 1));
}

// ARC-3 by identity: whatever name, alias or re-export carries it, a builder of the
// dependencies is reached only from its own module and from the entry point. The
// TypeScript checker resolves every reference to its declaration.
const parsed = ts.getParsedCommandLineOfConfigFile(
  join(root, 'tsconfig.json'),
  {},
  { ...ts.sys, onUnRecoverableConfigFileDiagnostic: () => undefined },
);
const program = ts.createProgram({
  rootNames: files.map((f) => f.abs),
  options: { ...(parsed?.options ?? {}), noEmit: true },
});
const checker = program.getTypeChecker();
const declarationOf = (node) => {
  let symbol = checker.getSymbolAtLocation(node);
  if (symbol && symbol.flags & ts.SymbolFlags.Alias) symbol = checker.getAliasedSymbol(symbol);
  const declaration = symbol?.declarations?.[0];
  if (!declaration) return null;
  return { name: symbol.name, file: relative(root, declaration.getSourceFile().fileName).split(sep).join('/') };
};
// Declarations of the builders: their module, and the files allowed to reach them.
const IDENTITIES = [
  {
    name: 'createSession',
    where: `lib/auth and ${ENTRY}`,
    file: /^lib\/auth\/session\.ts$/,
    allowed: (rel) => rel === ENTRY || rel.startsWith('lib/auth/'),
  },
  {
    name: 'createApiClient',
    where: `lib/api and ${ENTRY}`,
    file: /^lib\/api\/client\.ts$/,
    allowed: (rel) => rel === ENTRY || rel.startsWith('lib/api/'),
  },
  {
    name: 'createI18n',
    where: `lib/i18n and ${ENTRY}`,
    file: /^lib\/i18n\/index\.ts$/,
    allowed: (rel) => rel === ENTRY || rel.startsWith('lib/i18n/'),
  },
  {
    name: 'QueryClient',
    where: 'lib/api/SessionCache.tsx',
    file: /node_modules\/@tanstack\/query-core\//,
    allowed: (rel) => rel === 'lib/api/SessionCache.tsx',
    onlyNew: true,
  },
];
for (const { abs, rel } of files) {
  const sf = program.getSourceFile(abs);
  if (!sf) continue;
  const fileOf = (declaration) => relative(root, declaration.getSourceFile().fileName).split(sep).join('/');
  const identityOf = (name, declaration) =>
    declaration && IDENTITIES.find((i) => i.name === name && i.file.test(fileOf(declaration)));
  // What a call or a `new` really runs, whatever the form of its expression
  // (namespace, brackets, variable): the declaration its signature resolves to, and
  // for a `new` the class of the object built.
  const invoked = (node) => {
    const declaration = checker.getResolvedSignature(node)?.declaration;
    if (declaration && ts.isConstructorDeclaration(declaration) && declaration.parent.name)
      return identityOf(declaration.parent.name.text, declaration);
    if (declaration && 'name' in declaration && declaration.name && ts.isIdentifier(declaration.name)) {
      const found = identityOf(declaration.name.text, declaration);
      if (found) return found;
    }
    if (ts.isNewExpression(node)) {
      const symbol = checker.getTypeAtLocation(node).getSymbol();
      return symbol && identityOf(symbol.name, symbol.declarations?.[0]);
    }
    return undefined;
  };
  const visit = (node) => {
    if (ts.isNewExpression(node) || ts.isCallExpression(node)) {
      const identity = invoked(node);
      if (identity && !identity.allowed(rel)) {
        report(rel, node, sf, `${identity.name} invoked outside ${identity.where}: single entry point (ARC-3)`);
      }
    }
    if (ts.isIdentifier(node)) {
      const found = declarationOf(node);
      const identity = found && IDENTITIES.find((i) => i.name === found.name && i.file.test(found.file));
      if (identity && !identity.allowed(rel) && !identity.onlyNew) {
        report(
          rel,
          node,
          sf,
          `${identity.name} reached as ${node.text} outside ${identity.where}: single entry point (ARC-3)`,
        );
      }
    }
    ts.forEachChild(node, visit);
  };
  visit(sf);
}

if (violations.length) {
  console.error(`check-architecture: ${violations.length} violation(s)\n${violations.map((v) => `  ${v}`).join('\n')}`);
  process.exit(1);
}
console.log(
  `check-architecture: ${files.length} files, boundaries, entry point, globals, colours, texts, lists, images and storage respected`,
);
