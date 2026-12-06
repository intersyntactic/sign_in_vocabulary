import 'package:is_sign_in_vocabulary/bot_pool.dart';
import 'package:is_sign_in_vocabulary/is_sign_in_vocabulary.dart';
import 'package:test/test.dart';

/// A value a sender could paste in place of a name. Each refused value
/// below carries it verbatim, and no decoder here rewrites what it reads,
/// so a message that repeated the value would hold it.
const _secret = 'sk-planted-7f3a9c';

/// Matches a [FormatException] whose message and source both leave out
/// [_secret].
final _refusalWithoutSecret = isA<FormatException>()
    .having((e) => e.toString(), 'toString()', isNot(contains(_secret)))
    .having((e) => '${e.source}', 'source', isNot(contains(_secret)));

void main() {
  final refusedValues = <String, Object?>{
    'a string that is not a name': 'Bearer $_secret',
    'a name with a capital': 'X$_secret',
    'not a string': [_secret],
  };

  for (final MapEntry(key: description, value: json) in refusedValues.entries) {
    test('decodeSignIn refuses $description without repeating it', () {
      expect(() => decodeSignIn(json), throwsA(_refusalWithoutSecret));
    });

    test('decodeBotPool refuses $description without repeating it', () {
      expect(() => decodeBotPool(json), throwsA(_refusalWithoutSecret));
    });
  }
}
