import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:test/test.dart';

/// The files that decode, each with its public decoders by name.
const _decoderFiles = {
  'lib/src/wire.dart': {'decodeSignIn'},
  'lib/src/bot_pool.dart': {'decodeBotPool'},
};

/// Every place [source] builds or tears off a `FormatException`, as the
/// name of the function declaration it sits in ('' at top level).
///
/// Read from the parse tree, so a comment or a string can't count, and a
/// call, `new`, `const` and a `.new` tear-off all do. A `catch` clause's
/// `on FormatException` builds nothing and isn't counted.
List<String> formatExceptionSites(String source) {
  final sites = _Sites();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(sites);
  return sites.found;
}

class _Sites extends RecursiveAstVisitor<void> {
  final found = <String>[];

  void _record(AstNode node) => found.add(
    node.thisOrAncestorOfType<FunctionDeclaration>()?.name.lexeme ?? '',
  );

  @override
  void visitMethodInvocation(MethodInvocation node) {
    // A call `FormatException(...)`, prefixed or not, parses unresolved as
    // an invocation of that name.
    if (node.methodName.name == 'FormatException') _record(node);
    super.visitMethodInvocation(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    // A tear-off `FormatException.new` parses unresolved as this.
    if (node.prefix.name == 'FormatException' &&
        node.identifier.name == 'new') {
      _record(node);
    }
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    // A prefixed tear-off `core.FormatException.new` parses unresolved as
    // `.new` on the identifier `core.FormatException`.
    if (node.target case PrefixedIdentifier(:final identifier)
        when identifier.name == 'FormatException' &&
            node.propertyName.name == 'new') {
      _record(node);
    }
    super.visitPropertyAccess(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    // `new` and `const` name the class as a type, not an identifier.
    if (node.constructorName.type.name.lexeme == 'FormatException') {
      _record(node);
    }
    super.visitInstanceCreationExpression(node);
  }
}

/// Counts the calls to `_refused`.
class _RefusedCalls extends RecursiveAstVisitor<void> {
  var count = 0;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == '_refused') count++;
    super.visitMethodInvocation(node);
  }
}

/// Every way [source] could put a value into a refusal's message: an
/// interpolation of anything but `field` outside `_refused`'s own body,
/// and a `_refused` call whose field is not `field` or whose description
/// is not a plain literal. Each as its source text.
List<String> leakyMessageParts(String source) {
  final found = _LeakyParts();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(found);
  return found.found;
}

class _LeakyParts extends RecursiveAstVisitor<void> {
  final found = <String>[];

  @override
  void visitInterpolationExpression(InterpolationExpression node) {
    final inRefused =
        node.thisOrAncestorOfType<FunctionDeclaration>()?.name.lexeme ==
        '_refused';
    final allowed = inRefused ? const {'field', 'what'} : const {'field'};
    final expression = node.expression;
    if (expression is! SimpleIdentifier || !allowed.contains(expression.name)) {
      found.add(node.toSource());
    }
    super.visitInterpolationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == '_refused') {
      final arguments = node.argumentList.arguments;
      final fieldIsField = switch (arguments.firstOrNull) {
        SimpleIdentifier(name: 'field') => true,
        _ => false,
      };
      // The description is a plain literal, adjacent pieces included.
      final whatIsLiteral = switch (arguments.lastOrNull) {
        SimpleStringLiteral() => true,
        AdjacentStrings(:final strings) => strings.every(
          (s) => s is SimpleStringLiteral,
        ),
        _ => false,
      };
      if (arguments.length != 2 || !fieldIsField || !whatIsLiteral) {
        found.add(node.toSource());
      }
    }
    super.visitMethodInvocation(node);
  }
}

void main() {
  test('every way of building one is counted, a catch clause is not', () {
    expect(
      formatExceptionSites('''
import 'dart:core' as core;
// FormatException( in a comment
final s = 'FormatException(';
void a() => throw FormatException('x');
void b() => throw new FormatException('x');
void c() => throw const FormatException('x');
final d = FormatException.new;
void e() {
  try {} on FormatException {}
}
void f() => throw core.FormatException('x');
void g() => throw const core.FormatException('x');
final h = core.FormatException.new;
'''),
      ['a', 'b', 'c', '', 'f', 'g', ''],
    );
  });

  test('every way a value could reach a message is found', () {
    expect(
      leakyMessageParts(r'''
Never _refused(String field, String what) =>
    throw FormatException('$field: $what');
void ok(String field) {
  _refused(field, 'plain');
  _refused(field, 'two ' 'parts');
}
void bad(String field, String raw, String what) {
  _refused(field, 'not $raw');
  _refused(field, what);
  _refused('$field', 'plain');
  _refused(field, 'a ' 'b $raw');
  final s = 'echo ${raw.length}';
  _refused(raw, 'not a method');
  _refused(raw.toString(), 'plain');
}
'''),
      unorderedEquals([
        r'$raw',
        "_refused(field, 'not \$raw')",
        '_refused(field, what)',
        "_refused('\$field', 'plain')",
        r'$raw',
        "_refused(field, 'a ' 'b \$raw')",
        r'${raw.length}',
        "_refused(raw, 'not a method')",
        "_refused(raw.toString(), 'plain')",
      ]),
    );
  });

  for (final MapEntry(key: path, value: decoders) in _decoderFiles.entries) {
    group(path, () {
      late final source = File(path).readAsStringSync();

      test('puts no value into a refusal message', () {
        expect(
          leakyMessageParts(source),
          isEmpty,
          reason: 'a message holds only the field and a literal description',
        );
      });

      test('builds a FormatException only in _refused, once', () {
        expect(
          formatExceptionSites(source),
          ['_refused'],
          reason:
              'every refusal goes through _refused, which is never handed '
              'the refused value',
        );
      });

      test('the guards read what they guard', () {
        // The guards above pass on an empty answer, which an empty file, a
        // syntax error or decoders moved into a class would also give. So
        // check they saw the file: its public decoders by name, and both
        // refusals each decoder makes.
        final unit = parseString(content: source).unit;
        expect({
          for (final d in unit.declarations.whereType<FunctionDeclaration>())
            if (d.name.lexeme.startsWith('decode')) d.name.lexeme,
        }, decoders);
        final refusals = _RefusedCalls();
        unit.accept(refusals);
        expect(refusals.count, 2 * decoders.length);
      });
    });
  }
}
