// 「行かなかった」を押した予定。端末ごとの記録 (閉じた案内) から求める。
// 行った場所・行った日・「思い出にする？」を出すどの画面も、ここの値を使う (画面ごとに求めると、ずれる)。
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/hint_store.dart';
import 'app_controller.dart';

/// 「行かなかった」を押した予定の、閉じた案内の名前。変えると、押した記録が消える。
String skipMemoryHint(String planId) => 'skipMemory.$planId';

/// 「行かなかった」を押した予定の ID。アプリを起動し直しても、端末の記録から読む。
final skippedPlanIdsProvider = Provider<Set<String>>((ref) {
  // 押したらすぐ出し直す (閉じた案内の一覧は、この起動で閉じた分だけを持つ)
  ref.watch(dismissedHintsProvider);
  final plans =
      ref.watch(appControllerProvider.select((s) => s.value?.plans)) ??
      const [];
  final hints = ref.read(dismissedHintsProvider.notifier);
  return {
    for (final p in plans)
      if (hints.isDismissed(skipMemoryHint(p.id))) p.id,
  };
});
