import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/ui/app_mark.dart';

Widget scene({
  bool reduce = false,
  bool visible = true,
  PairPose pose = PairPose.walk,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: TickerMode(
    enabled: visible,
    child: Center(child: WalkingPair(pose)),
  ),
);

void main() {
  testWidgets('ふたりは一度だけ動き、再描画で繰り返さない', (t) async {
    for (final pose in PairPose.values) {
      await t.pumpWidget(scene(pose: pose));
      expect(t.binding.transientCallbackCount, greaterThan(0));
      final before = t.getRect(find.byType(WalkingPair));
      await t.pump(const Duration(milliseconds: 480));
      expect(t.getRect(find.byType(WalkingPair)), before);
      await t.pump(const Duration(milliseconds: 500));
      await t.pumpWidget(scene(pose: pose));
      expect(t.binding.transientCallbackCount, 0);
    }
  });
  testWidgets('動きを減らす設定と非表示タブでは停止し、表示時に再生する', (t) async {
    await t.pumpWidget(scene(reduce: true));
    expect(t.binding.transientCallbackCount, 0);
    await t.pumpWidget(scene(visible: false));
    expect(t.binding.transientCallbackCount, 0);
    await t.pumpWidget(scene());
    expect(t.binding.transientCallbackCount, greaterThan(0));
    await t.pumpWidget(scene(reduce: true));
    expect(t.binding.transientCallbackCount, 0);
    await t.pumpWidget(scene());
    await t.pumpWidget(scene(visible: false));
    expect(t.binding.transientCallbackCount, 0);
  });
}
