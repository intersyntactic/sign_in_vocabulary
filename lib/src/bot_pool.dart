/// A pool of bot sign-ins, by name, such as `teams`, that a trajectory
/// leases one bot from. A rule names the pool, never the bot, since it is
/// written before any bot is leased.
final class BotPool {
  const BotPool._(this.name);

  /// [raw] as a bot pool's name, or null unless it is lowercase letters,
  /// digits, `-` and `_`.
  static BotPool? parse(String raw) =>
      _name.hasMatch(raw) ? BotPool._(raw) : null;

  final String name;

  @override
  bool operator ==(Object other) => other is BotPool && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => name;
}

final _name = RegExp(r'^[a-z0-9][a-z0-9_-]*$');

/// Refuses [field] as [what]. Every decode refusal in this file goes
/// through here, and it is never given the refused value: a sender could
/// paste a token where a name goes, and an exception's message ends up in
/// logs with readers the logbook doesn't have. [field] is the label the
/// decoder's caller passed, so a caller must never pass data as it.
Never _refused(String field, String what) =>
    throw FormatException('$field: $what');

Object? encodeBotPool(BotPool pool) => pool.name;

BotPool decodeBotPool(Object? json, [String field = 'botPool']) {
  final raw = switch (json) {
    final String s => s,
    _ => _refused(field, 'not a string'),
  };
  return BotPool.parse(raw) ?? _refused(field, 'not a bot pool');
}
