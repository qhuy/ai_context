// Static checks of the Flutter front (ARC-2, ARC-3, PRF-4, UX-1, security,
// rule tech-flutter.md), run by `make lint` and by test/architecture_test.dart.
// Every Dart file of lib/ (generated localisations excepted) is resolved by
// the Dart analyser: an import is checked by the file it reaches (relative
// paths, `..`, conditional imports, exports and parts included), and a
// construction by the class it builds (an alias, a prefix or a typedef does
// not hide it).
//
//   dart run tool/architecture.dart [<app directory>]
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

Future<void> main(List<String> args) async {
  final root = Directory(
    Directory(args.isEmpty ? '.' : args.first).absolute.uri
        .normalizePath()
        .toFilePath(),
  );
  final violations = await checkArchitecture(root);
  for (final violation in violations) {
    stderr.writeln(violation);
  }
  if (violations.isEmpty) {
    stdout.writeln('check-architecture: $_count files of lib/, no violation');
  } else {
    stderr.writeln('check-architecture: ${violations.length} violation(s)');
    exitCode = 1;
  }
}

var _count = 0;

/// One violation: `lib/<file>:<line>: <rule>`.
Future<List<String>> checkArchitecture(Directory root) async {
  final lib = Directory(
    Uri.directory(root.absolute.path)
        .resolve('lib')
        .normalizePath()
        .toFilePath(),
  );
  final paths =
      lib
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => File(f.path).absolute.uri.normalizePath().toFilePath())
          .where((p) => p.endsWith('.dart') && !_generated(p))
          .toList()
        ..sort();
  _count = paths.length;
  final collection = AnalysisContextCollection(
    includedPaths: [lib.path.replaceFirst(RegExp(r'/$'), '')],
  );
  final violations = <String>[];
  for (final path in paths) {
    final session = collection.contextFor(path).currentSession;
    final result = await session.getResolvedUnit(path);
    if (result is! ResolvedUnitResult) {
      violations.add('${_relative(root, path)}:1: not analysable');
      continue;
    }
    final file = _relative(root, path);
    final checker = _Checker(root, file, result);
    result.unit.accept(checker);
    violations.addAll(checker.violations);
  }
  return violations;
}

bool _generated(String path) =>
    RegExp(r'lib/l10n/app_localizations[^/]*\.dart$')
        .hasMatch(path.replaceAll(r'\', '/'));

String _relative(Directory root, String path) {
  final base = Uri.directory(root.absolute.path)
      .normalizePath()
      .toFilePath()
      .replaceAll(r'\', '/');
  final normalised = path.replaceAll(r'\', '/');
  return normalised.startsWith(base)
      ? normalised.substring(base.length)
      : normalised;
}

/// Where a file of lib/ sits: `main`, `app`, `core/<module>`, `ui`, `l10n`,
/// `features/<feature>/<layer>`.
({String zone, String? feature, String? layer, String? module}) _place(
  String file,
) {
  final parts = file.split('/');
  if (parts.length < 2 || parts[0] != 'lib') {
    return (zone: 'outside', feature: null, layer: null, module: null);
  }
  if (parts.length == 2) {
    return (
      zone: parts[1] == 'main.dart' ? 'main' : 'root',
      feature: null,
      layer: null,
      module: null,
    );
  }
  switch (parts[1]) {
    case 'features':
      return (
        zone: 'features',
        feature: parts[2],
        layer: parts.length > 4 ? parts[3] : null,
        module: null,
      );
    case 'core':
      return (
        zone: 'core',
        feature: null,
        layer: null,
        module: parts.length > 3 ? parts[2] : null,
      );
    default:
      return (zone: parts[1], feature: null, layer: null, module: null);
  }
}

const _forbiddenPackages = {
  'provider': 'a second state management solution is forbidden (Riverpod only)',
  'flutter_bloc':
      'a second state management solution is forbidden (Riverpod only)',
  'bloc': 'a second state management solution is forbidden (Riverpod only)',
  'get': 'a second state management solution is forbidden (Riverpod only)',
  'shared_preferences': 'tokens and personal data live in the secure storage only, never SharedPreferences',
  'webview_flutter': 'no embedded web view: the sign-in opens in the system browser (MASVS-PLATFORM-2)',
  'flutter_inappwebview': 'no embedded web view: the sign-in opens in the system browser (MASVS-PLATFORM-2)',
  'material_ui': 'shadcn_ui replaces Material: no Material import',
  'cupertino_ui': 'shadcn_ui replaces Material: no Cupertino import',
};

/// Classes built only at the single entry point (ARC-3), and the file of each
/// plugin wrapper allowed to build its plugin with its defaults.
const _wiredOnce = {
  'Session': 'package:app/core/auth/session.dart',
  'OidcClient': 'package:app/core/auth/oidc.dart',
  'SessionAdapter': 'package:app/core/api/session_adapter.dart',
  'DeviceSecureStore': 'package:app/core/storage/secure_store.dart',
  'SystemBrowserAgent': 'package:app/core/auth/authorization_agent.dart',
  'ApiClient': 'package:api_client/src/api.dart',
  'Dio': 'package:dio/src/dio.dart',
};
const _pluginWrappers = {
  'FlutterAppAuth': 'lib/core/auth/authorization_agent.dart',
  'FlutterSecureStorage': 'lib/core/storage/secure_store.dart',
};
const _scopes = {
  'ProviderScope',
  'UncontrolledProviderScope',
  'ProviderContainer',
};

class _Checker extends RecursiveAstVisitor<void> {
  _Checker(this.root, this.file, this.result) : place = _place(file);

  final Directory root;
  final String file;
  final ResolvedUnitResult result;
  final ({String zone, String? feature, String? layer, String? module}) place;
  final List<String> violations = [];

  void _report(AstNode node, String rule) {
    final line = result.lineInfo.getLocation(node.offset).lineNumber;
    violations.add('$file:$line: $rule');
  }

  bool get _isWidgetCode =>
      place.zone == 'app' ||
      place.zone == 'ui' ||
      (place.zone == 'features' && place.layer == 'presentation');

  // ─── Imports (ARC-2) ───

  @override
  void visitImportDirective(ImportDirective node) {
    _directive(node, node.uri.stringValue, node.configurations);
    super.visitImportDirective(node);
  }

  @override
  void visitExportDirective(ExportDirective node) {
    _directive(node, node.uri.stringValue, node.configurations);
    super.visitExportDirective(node);
  }

  @override
  void visitPartDirective(PartDirective node) {
    _directive(node, node.uri.stringValue, const []);
    super.visitPartDirective(node);
  }

  void _directive(
    AstNode node,
    String? uri,
    List<Configuration> configurations,
  ) {
    for (final target in [
      uri,
      for (final c in configurations) c.uri.stringValue,
    ]) {
      if (target != null) _target(node, target);
    }
  }

  void _target(AstNode node, String uri) {
    final String? internal;
    String? package;
    if (uri.startsWith('package:app/')) {
      internal = _normalise('lib/${uri.substring('package:app/'.length)}');
    } else if (uri.startsWith('package:')) {
      internal = null;
      package = uri.substring('package:'.length).split('/').first;
    } else if (uri.startsWith('dart:')) {
      internal = null;
      // Sockets and HTTP outside lib/core would bypass the session and the
      // single HTTP client (rule stack-auth.md).
      if ({'dart:io', 'dart:html', 'dart:ffi'}.contains(uri) &&
          place.zone != 'core') {
        _report(node, 'network access stays in lib/core: no $uri outside');
      }
    } else {
      final dir = file.substring(0, file.lastIndexOf('/'));
      internal = _normalise('$dir/$uri');
    }
    if (package != null) {
      _package(node, package, uri);
      return;
    }
    if (internal == null) return;
    if (!internal.startsWith('lib/')) {
      _report(node, 'lib/ never imports a file outside lib/ ($uri)');
      return;
    }
    final to = _place(internal);
    switch (place.zone) {
      case 'features':
        if (to.zone == 'features' && to.feature != place.feature) {
          _report(node, 'a feature never imports another one (${to.feature})');
        }
        if (to.zone == 'app' || to.zone == 'main') {
          _report(node, 'app/ is imported by lib/main.dart only');
        }
        if (place.layer == 'domain' &&
            (to.zone != 'features' || to.layer != 'domain')) {
          _report(
            node,
            'domain/ is plain Dart: it imports its own domain/ only',
          );
        }
        if (place.layer == 'presentation' &&
            to.zone == 'features' &&
            to.layer == 'data') {
          _report(node, 'screens use application/, never data/');
        }
      case 'core':
        if (to.zone != 'core' && to.zone != 'l10n') {
          _report(node, 'core/ depends on core/ and l10n/ only');
        }
      case 'ui':
        if (to.zone != 'ui' && to.zone != 'l10n') {
          _report(node, 'ui/ depends on ui/ and l10n/ only');
        }
      case 'l10n':
        if (to.zone != 'l10n') _report(node, 'l10n/ depends on nothing');
      case 'app':
        if (to.zone == 'main') {
          _report(node, 'app/ is imported by lib/main.dart only');
        }
      case _:
        break;
    }
  }

  void _package(AstNode node, String package, String uri) {
    final rule = _forbiddenPackages[package];
    if (rule != null) _report(node, rule);
    if (uri == 'package:flutter/material.dart' ||
        uri == 'package:flutter/cupertino.dart') {
      _report(node, 'shadcn_ui replaces Material: no Material import');
    }
    if (place.zone == 'features' &&
        place.layer == 'domain' &&
        {
          'flutter',
          'flutter_riverpod',
          'riverpod',
          'api_client',
          'dio',
          'shadcn_ui',
        }.contains(package)) {
      _report(
        node,
        'domain/ is plain Dart: no Flutter, Riverpod, HTTP nor generated client',
      );
    }
    final dataLayer = place.zone == 'features' && place.layer == 'data';
    if (package == 'api_client' &&
        !(dataLayer ||
            (place.zone == 'core' && place.module == 'api') ||
            file == 'lib/app/composition.dart')) {
      _report(
        node,
        'the generated client stays in data/ (and core/api, app/composition.dart)',
      );
    }
    if ({
          'http',
          'web_socket_channel',
          'socket_io_client',
          'grpc',
        }.contains(package) &&
        place.zone != 'core') {
      _report(
        node,
        'network access stays in lib/core: no package:$package outside',
      );
    }
    if (package == 'dio' &&
        !(place.zone == 'core' || file == 'lib/app/composition.dart')) {
      _report(node, 'dio is used in lib/core only: no network call outside');
    }
    if (package == 'flutter_appauth' &&
        !(place.zone == 'core' && place.module == 'auth')) {
      _report(node, 'flutter_appauth is used in lib/core/auth only');
    }
    if (package == 'flutter_secure_storage' &&
        !(place.zone == 'core' && place.module == 'storage')) {
      _report(node, 'flutter_secure_storage is used in lib/core/storage only');
    }
  }

  static String _normalise(String path) {
    final out = <String>[];
    for (final part in path.split('/')) {
      if (part == '..') {
        if (out.isNotEmpty) out.removeLast();
      } else if (part != '.' && part.isNotEmpty) {
        out.add(part);
      }
    }
    return out.join('/');
  }

  // ─── Global state (ARC-3) ───

  @override
  void visitTopLevelVariableDeclaration(TopLevelVariableDeclaration node) {
    _variables(node, node.variables);
    super.visitTopLevelVariableDeclaration(node);
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (node.isStatic) _variables(node, node.fields);
    super.visitFieldDeclaration(node);
  }

  void _variables(AstNode node, VariableDeclarationList list) {
    if (list.isConst) return;
    for (final variable in list.variables) {
      final type = variable.declaredFragment?.element.type;
      if (!list.isFinal || list.isLate || !_immutable(type)) {
        _report(
          variable,
          'mutable global state is forbidden (const, or a final provider or RegExp)',
        );
      }
    }
  }

  // A list of widgets given by the caller (actions of a page): composition,
  // not data.
  static bool _widgets(DartType? type) {
    if (type is! InterfaceType || type.typeArguments.length != 1) return false;
    final item = type.typeArguments.single;
    return item is InterfaceType &&
        [item, ...item.allSupertypes].any(
          (t) =>
              t.element.name == 'Widget' &&
              t.element.library.uri.toString().startsWith('package:flutter/'),
        );
  }

  static bool _immutable(DartType? type) {
    if (type is! InterfaceType) return false;
    final name = type.element.name ?? '';
    final library = type.element.library.uri.toString();
    final riverpod =
        library.startsWith('package:riverpod/') ||
        library.startsWith('package:flutter_riverpod/');
    return (riverpod && name.contains('Provider')) ||
        (name == 'RegExp' && library == 'dart:core');
  }

  // ─── Constructions ───

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final element = node.constructorName.element;
    final type = element?.enclosingElement;
    final name = type?.name ?? '';
    final library = type?.library.uri.toString() ?? '';
    if (_wiredOnce[name] == library && file != 'lib/app/composition.dart') {
      _report(
        node,
        'single entry point: $name is built in lib/app/composition.dart only',
      );
    }
    final wrapper = _pluginWrappers[name];
    if (wrapper != null && file != wrapper) {
      _report(
        node,
        'single entry point: $name is built by its wrapper $wrapper only',
      );
    }
    if (_scopes.contains(name) &&
        library.contains('riverpod') &&
        file != 'lib/main.dart') {
      _report(
        node,
        'single entry point: $name is created in lib/main.dart only',
      );
    }
    final flutterWidget = library.startsWith('package:flutter/');
    final constructor = element?.name;
    final unnamed =
        constructor == null || constructor.isEmpty || constructor == 'new';
    if (flutterWidget &&
        (name == 'ListView' || name == 'GridView') &&
        unnamed) {
      _report(
        node,
        'lists are virtualised: $name.builder, never $name(children: ...) (PRF-4)',
      );
    }
    if (flutterWidget && {'Column', 'Row', 'Wrap', 'ListBody'}.contains(name)) {
      final children = _named(node.argumentList, 'children');
      if (children is ListLiteral &&
          children.elements.any(
            (e) =>
                e is ForElement ||
                (e is SpreadElement &&
                    e.expression is! ListLiteral &&
                    !_widgets(e.expression.staticType)),
          )) {
        _report(
          node,
          'a dynamic list is virtualised (ListView.builder), never built at once in a $name (PRF-4)',
        );
      }
      if (children is MethodInvocation || children is PropertyAccess) {
        _report(
          node,
          'a dynamic list is virtualised (ListView.builder), never built at once in a $name (PRF-4)',
        );
      }
    }
    if (flutterWidget && name == 'Image') {
      final args = node.argumentList.arguments
          .whereType<NamedArgument>()
          .map((a) => a.name.lexeme)
          .toSet();
      final sized =
          (args.contains('width') && args.contains('height')) ||
          (args.contains('cacheWidth') || args.contains('cacheHeight'));
      if (!sized) {
        _report(
          node,
          'images are sized: width and height, or cacheWidth (PRF-4)',
        );
      }
    }
    if ((name == 'Color' && library.startsWith('dart:ui')) &&
        file != 'lib/app/theme/app_theme.dart') {
      _report(
        node,
        'colours come from the theme (lib/app/theme): use a token of the theme',
      );
    }
    if (_isWidgetCode && name == 'Text' && flutterWidget) {
      final first = node.argumentList.arguments.firstOrNull;
      if (first != null &&
          first is! NamedArgument &&
          _literalText(first.argumentExpression)) {
        _report(
          node,
          'texts come from the ARB files: use a translation key (UX-1)',
        );
      }
    }
    if (_isWidgetCode) {
      for (final argument
          in node.argumentList.arguments.whereType<NamedArgument>()) {
        if (_textArguments.contains(argument.name.lexeme) &&
            _literalText(argument.argumentExpression)) {
          _report(
            argument,
            'texts come from the ARB files: use a translation key (UX-1)',
          );
        }
      }
    }
    super.visitInstanceCreationExpression(node);
  }

  static const _textArguments = {
    'label',
    'semanticsLabel',
    'semanticLabel',
    'tooltip',
    'message',
    'detail',
    'title',
    'hintText',
  };

  static bool _literalText(Expression expression) {
    if (expression is SimpleStringLiteral) {
      return RegExp('[A-Za-z]').hasMatch(expression.value);
    }
    if (expression is StringInterpolation) {
      return expression.elements.whereType<InterpolationString>().any(
        (s) => RegExp('[A-Za-z]').hasMatch(s.value),
      );
    }
    if (expression is AdjacentStrings) {
      return expression.strings.any(_literalText);
    }
    return false;
  }

  static Expression? _named(ArgumentList list, String name) {
    for (final argument in list.arguments.whereType<NamedArgument>()) {
      if (argument.name.lexeme == name) return argument.argumentExpression;
    }
    return null;
  }

  // ─── Security ───

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    final element = node.methodName.element;
    final library = element?.library?.uri.toString() ?? '';
    if ((name == 'print' && library == 'dart:core') ||
        (name == 'debugPrint' && library.startsWith('package:flutter/'))) {
      _report(
        node,
        'print and debugPrint are forbidden: use the logger of lib/core/logging',
      );
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (element is InterfaceElement &&
        element.name == 'Colors' &&
        element.library.uri.toString().startsWith('package:flutter/') &&
        file != 'lib/app/theme/app_theme.dart') {
      _report(
        node,
        'colours come from the theme (lib/app/theme): use a token of the theme',
      );
    }
    if (node.name == 'badCertificateCallback') {
      _report(
        node,
        'TLS certificates are always checked: no badCertificateCallback',
      );
    }
    super.visitSimpleIdentifier(node);
  }
}
