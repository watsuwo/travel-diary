// 画面カタログの全部 (A・H・P・C・M・W・S の 136 画面) を 1 回で撮る。
// 実行のしかたは同じフォルダの README.md。分けて撮るときは a・p・c・m・ws の *_test.dart を単独で動かす。
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/ui/app_mark.dart';

import 'a_test.dart';
import 'c_test.dart';
import 'm_test.dart';
import 'p_test.dart';
import 'ws_test.dart';

void main() {
  final b = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // ずっと続くキャラクターの動きは、止まるのを待つ操作 (pumpAndSettle) を終わらせないので止める
  WalkingPair.idle = false;
  registerA(b);
  registerH(b);
  registerP(b);
  registerC(b);
  registerM(b);
  registerW(b);
  registerS(b);
}
