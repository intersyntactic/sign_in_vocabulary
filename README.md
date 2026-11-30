# is_sign_in_vocabulary

`SignIn`: one of the person's sign-ins, by name, such as `some-bot`. Never
the secret: the driver holds that, so it reaches neither a tool nor the
logbook. `SignIn.parse` returns null unless the name is lowercase letters,
digits, `-` and `_`, starting with a letter or digit.

`encodeSignIn` / `decodeSignIn` carry it as a JSON string. A decode throws a
`FormatException` naming the field.

`BotPool`: a pool of bot sign-ins, by name, such as `teams`, that a
trajectory leases one bot from. A rule names the pool, never the bot, since
it is written before any bot is leased. `BotPool.parse` takes the same names
as `SignIn.parse`, and `encodeBotPool` / `decodeBotPool` carry it as a JSON
string the same way.

`BotPool` is a separate import:

```dart
import 'package:is_sign_in_vocabulary/bot_pool.dart';
```

The main library does not export it because `is_effects` 0.19 and earlier
import the main library and declare a `BotPool` of their own. Exporting it
there would make the name ambiguous, and those versions would no longer
compile for anyone still resolving them.

It holds types and does nothing, and depends on nothing but `dart:core`.
