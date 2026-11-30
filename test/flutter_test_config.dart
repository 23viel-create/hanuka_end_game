import 'dart:async';

import 'package:hanukkah_hunt/widgets/fireworks.dart';

/// Runs before every test file: the Victory screen's fireworks loop forever,
/// which would make `pumpAndSettle` time out, so tests get a static frame.
/// (The screenshot test re-enables them and uses bounded pumps.)
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Fireworks.enabled = false;
  await testMain();
}
