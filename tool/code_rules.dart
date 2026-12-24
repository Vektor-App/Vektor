import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

typedef Violation = ({String path, int line, String rule, String message});

const _serverLib = 'server/lib/';
const _storeDir = 'server/lib/src/store';
const _lifecycleMethods = {'initState', 'didChangeDependencies'};
final _storeDbPath = RegExp(r'^server/(lib/src/store|bin|test)/');
final _productionPath = RegExp(
  r'^(server/lib|server/bin|app/lib|packages/[^/]+/lib)/',
);

Future<void> main(List<String> args) async {
  final violations = await checkCodeRules(args.firstOrNull ?? '.');

  for (final v in violations) {
    stderr.writeln('${v.path}:${v.line}: ${v.rule}: ${v.message}');
  }

  if (violations.isNotEmpty) exitCode = 1;
}

/// Checks every pubspec.yaml and Dart file under [root].
Future<List<Violation>> checkCodeRules(String root) async {
  final rootPath = Directory(root).resolveSymbolicLinksSync();
  final violations = <Violation>[];
  final toResolve = <String>[];

  for (final path in projectFiles(rootPath)) {
    final absolute = p.join(rootPath, path);

    if (p.basename(path) == 'pubspec.yaml') {
      violations.addAll(_checkPubspec(path, File(absolute)));
    } else if (path.endsWith('.dart')) {
      final parsed = parseString(
        content: File(absolute).readAsStringSync(),
        path: absolute,
        throwIfDiagnostics: false,
      );
      violations.addAll(_checkDirectives(path, parsed));

      // Resolving is slow. Outside server/lib only these names need types.
      if (path.startsWith(_serverLib) ||
          _mentions(parsed.unit.beginToken, {'query', ..._lifecycleMethods})) {
        toResolve.add(path);
      }
    }
  }

  if (toResolve.isNotEmpty) {
    final contexts = AnalysisContextCollection(
      includedPaths: [for (final path in toResolve) p.join(rootPath, path)],
    );

    for (final path in toResolve) {
      final absolute = p.join(rootPath, path);
      final result = await contexts
          .contextFor(absolute)
          .currentSession
          .getResolvedUnit(absolute);

      if (result is! ResolvedUnitResult) {
        throw StateError('Cannot resolve $path: $result');
      }

      result.unit.accept(_ResolvedVisitor(path, result, violations));
    }

    await contexts.dispose();
  }

  return violations;
}

/// Paths of the project files relative to [root], without hidden and generated
/// directories, sorted.
List<String> projectFiles(String root) {
  final paths = <String>[];

  void walk(Directory directory) {
    for (final entity in directory.listSync(followLinks: false)) {
      final name = p.basename(entity.path);

      if (entity is File) {
        paths.add(
          p.posix.joinAll(p.split(p.relative(entity.path, from: root))),
        );
      } else if (entity is Directory &&
          !name.startsWith('.') &&
          name != 'build') {
        walk(entity);
      }
    }
  }

  walk(Directory(root));

  return paths..sort();
}

List<Violation> _checkPubspec(String path, File file) {
  final pubspec = loadYamlNode(file.readAsStringSync());
  if (pubspec is! YamlMap) return [];

  return [
    for (final section in [
      'dependencies',
      'dev_dependencies',
      'dependency_overrides',
    ])
      if (pubspec.nodes[section] case final YamlMap dependencies)
        for (final name in dependencies.nodes.keys.cast<YamlScalar>())
          if (name.value == 'flutter_hooks')
            (
              path: path,
              line: name.span.start.line + 1,
              rule: 'flutter_hooks',
              message: 'flutter_hooks is not allowed (D-16)',
            ),
  ];
}

List<Violation> _checkDirectives(String path, ParseStringResult parsed) {
  final violations = <Violation>[];

  for (final directive
      in parsed.unit.directives.whereType<NamespaceDirective>()) {
    final uris = [
      directive.uri.stringValue,
      for (final configuration in directive.configurations)
        configuration.uri.stringValue,
    ].nonNulls;
    final line = parsed.lineInfo.getLocation(directive.offset).lineNumber;

    if ((directive is ExportDirective || !_storeDbPath.hasMatch(path)) &&
        uris.any((uri) => _isStoreDb(path, uri))) {
      violations.add((
        path: path,
        line: line,
        rule: 'scoped_db_query_outside_store',
        message:
            'store/db.dart is imported only in $_storeDir, server/bin and '
            'server/test, and never exported (D-17)',
      ));
    }

    if (_productionPath.hasMatch(path) &&
        p.posix.basename(path) != 'testing.dart' &&
        uris.any((uri) => p.posix.basename(uri) == 'testing.dart')) {
      violations.add((
        path: path,
        line: line,
        rule: 'testing_import',
        message: 'production code does not import a testing.dart (T-E3)',
      ));
    }
  }

  return violations;
}

bool _isStoreDb(String path, String uri) =>
    uri == 'package:vektor_server/src/store/db.dart' ||
    p.posix.normalize(p.posix.join(p.posix.dirname(path), uri)) ==
        '$_storeDir/db.dart';

bool _mentions(Token first, Set<String> names) {
  for (Token? t = first; t != null && !t.isEof; t = t.next) {
    if (names.contains(t.lexeme)) return true;
  }

  return false;
}

class _ResolvedVisitor extends RecursiveAstVisitor<void> {
  _ResolvedVisitor(this._path, this._result, this._violations);

  final String _path;
  final ResolvedUnitResult _result;
  final List<Violation> _violations;

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (_lifecycleMethods.contains(node.name.lexeme)) {
      for (final offender in _sideEffects(node)) {
        _add(
          offender,
          'lifecycle_side_effect',
          '${node.name.lexeme} may only call super.${node.name.lexeme}() and '
              'assign constructor calls without side effects (D-16)',
        );
      }
    }

    super.visitMethodDeclaration(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_isScopedDbQuery(node.methodName.element) &&
        p.posix.isWithin(_storeDir, _path) &&
        !_isConstantString(node.argumentList.arguments.firstOrNull)) {
      _addSqlNotConstant(node);
    }

    super.visitMethodInvocation(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final parent = node.parent;

    if (parent is! ConstructorName) _checkClockAndRandom(node, node.element);

    if (_isScopedDbQuery(node.element)) {
      _checkQueryUse(
        node,
        isCall: parent is MethodInvocation && parent.methodName == node,
      );
    }

    super.visitSimpleIdentifier(node);
  }

  @override
  void visitPatternField(PatternField node) {
    if (_isScopedDbQuery(node.element)) _checkQueryUse(node, isCall: false);

    super.visitPatternField(node);
  }

  @override
  void visitConstructorName(ConstructorName node) {
    _checkClockAndRandom(node, node.element);

    super.visitConstructorName(node);
  }

  // References in documentation are not uses.
  @override
  void visitComment(Comment node) {}

  void _checkQueryUse(AstNode node, {required bool isCall}) {
    if (!p.posix.isWithin(_storeDir, _path)) {
      _add(
        node,
        'scoped_db_query_outside_store',
        'ScopedDb.query is used only in $_storeDir (D-17)',
      );
    } else if (!isCall) {
      _addSqlNotConstant(node);
    }
  }

  void _checkClockAndRandom(AstNode node, Element? element) {
    if (!_path.startsWith(_serverLib) || element is! ConstructorElement) return;

    final isSystem = switch (element.enclosingElement.name) {
      'DateTime' =>
        element.library.isDartCore &&
            {'now', 'timestamp'}.contains(element.name),
      'Random' => element.library.uri == Uri.parse('dart:math'),
      _ => false,
    };

    if (isSystem) {
      _add(
        node,
        'system_clock_or_random',
        'server/lib reads time from Clock and randomness from RandomSource',
      );
    }
  }

  Iterable<AstNode> _sideEffects(MethodDeclaration method) {
    final name = method.name.lexeme;

    return switch (method.body) {
      BlockFunctionBody(:final block) => block.statements.where(
        (s) => s is! ExpressionStatement || !_isAllowed(s.expression, name),
      ),
      ExpressionFunctionBody(:final expression) => [
        if (!_isAllowed(expression, name)) expression,
      ],
      _ => const [],
    };
  }

  bool _isAllowed(Expression expression, String method) => switch (expression) {
    MethodInvocation(target: SuperExpression(), :final methodName) =>
      methodName.name == method,
    AssignmentExpression(
      operator: Token(type: TokenType.EQ || TokenType.QUESTION_QUESTION_EQ),
      rightHandSide: InstanceCreationExpression() ||
          DotShorthandConstructorInvocation(),
    ) =>
      !_SideEffectFinder.find(expression),
    _ => false,
  };

  void _addSqlNotConstant(AstNode node) => _add(
    node,
    'sql_not_constant',
    'ScopedDb.query is called directly, with a constant string without '
        'interpolation as sql (T-T5)',
  );

  void _add(AstNode node, String rule, String message) => _violations.add((
    path: _path,
    line: _result.lineInfo.getLocation(node.offset).lineNumber,
    rule: rule,
    message: message,
  ));
}

bool _isScopedDbQuery(Element? element) =>
    element?.name == 'query' && element?.enclosingElement?.name == 'ScopedDb';

bool _isConstantString(AstNode? sql) => switch (sql) {
  SimpleStringLiteral() => true,
  AdjacentStrings(:final strings) => strings.every(_isConstantString),
  Identifier(:final element) => _isConstant(element),
  PropertyAccess(:final propertyName) => _isConstant(propertyName.element),
  _ => false,
};

bool _isConstant(Element? element) => switch (element) {
  PropertyAccessorElement(:final variable) => variable.isConst,
  VariableElement(:final isConst) => isConst,
  _ => false,
};

/// Finds a function call or a constructor that starts work by itself. Bodies of
/// callbacks do not run at this moment and are skipped.
class _SideEffectFinder extends GeneralizingAstVisitor<void> {
  bool _found = false;

  static bool find(AstNode node) {
    final finder = _SideEffectFinder();
    node.accept(finder);

    return finder._found;
  }

  @override
  void visitInvocationExpression(InvocationExpression node) => _found = true;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (_isAsync(node.staticType)) _found = true;

    super.visitInstanceCreationExpression(node);
  }

  // Extends InvocationExpression, but is a constructor call.
  @override
  void visitDotShorthandConstructorInvocation(
    DotShorthandConstructorInvocation node,
  ) {
    if (_isAsync(node.staticType)) _found = true;

    node.visitChildren(this);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {}

  bool _isAsync(DartType? type) =>
      type is InterfaceType &&
      [type, ...type.allSupertypes].any(
        (t) =>
            {'Future', 'Timer', 'Stream'}.contains(t.element.name) &&
            t.element.library.uri == Uri.parse('dart:async'),
      );
}
