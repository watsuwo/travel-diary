import 'dart:async';

import 'package:odekake_techo/ui/app_mark.dart';

/// ずっと続くキャラクターの動きは、止まるのを待つテスト (pumpAndSettle) が終わらなくなるので止める。
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  WalkingPair.idle = false;
  await testMain();
}
