// イベントの状態 (docs/DESIGN.md の「イベント」)。読むのは data/event_service.dart、出すのは ui/events_*.dart。
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/event_service.dart';
import '../domain/events.dart';
import 'app_controller.dart';

/// ペアが受け取っている都道府県の一覧。イベントを使えない版 (Firebase につないでいない)・ペアがない・
/// 受け取っていないときは null。読めなかったときはエラーになるが、アプリのほかの部分は止めない
/// (一覧の画面だけが「読み込めませんでした」を出す)。
final eventFeedProvider = StreamProvider<EventFeed?>((ref) {
  final service = ref.watch(eventServiceProvider);
  final region = ref.watch(
    appControllerProvider.select((s) {
      final pair = s.value?.pair;
      return pair == null || pair.isUnpaired ? null : pair.eventRegion;
    }),
  );
  if (service == null || region == null) return Stream.value(null);
  return service.watch(region);
});

/// 受け取れる都道府県 (設定の画面で選ぶ)。
final eventRegionsProvider = FutureProvider<List<EventRegion>>((ref) async {
  final service = ref.watch(eventServiceProvider);
  return service == null ? const [] : service.regions();
});

/// ホームの「近くのイベントを受け取る」を「あとで」で閉じた記録の名前 (端末に記録する)。
const eventsIntroHint = 'eventsIntro';
