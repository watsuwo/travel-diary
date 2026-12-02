// 行きたい場所に「行った」か・次の予定はいつか。どの画面もここの値を使う (画面ごとに求めると、ずれる)。
// 「行かなかった」を押した予定は、端末ごとの記録 (閉じた案内) から求める。
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/hint_store.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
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

/// 行きたい場所ごとの、これからの予定と最後に行った日 (場所の ID → [PlaceVisit])。今日の日付ごとに求める。
/// 一覧の 1 行ずつで予定と思い出を見直さず、ここで 1 回だけ求めて、一覧・詳細・選ぶ一覧・ホームで同じ結果を使う。
final placeVisitsProvider = Provider.family<Map<String, PlaceVisit>, DateTime>((
  ref,
  today,
) {
  final data = ref.watch(
    appControllerProvider.select(
      (s) => (plans: s.value?.plans, memories: s.value?.memories),
    ),
  );
  return placeVisits(
    data.plans ?? const [],
    data.memories ?? const [],
    today,
    skipped: ref.watch(skippedPlanIdsProvider),
  );
});

/// 今日の [placeVisitsProvider] の、その場所の分。
PlaceVisit watchPlaceVisit(WidgetRef ref, String placeId) {
  final today = dateOnly(ref.watch(clockProvider)());
  return ref.watch(placeVisitsProvider(today))[placeId] ?? PlaceVisit.none;
}

/// 今日の [placeVisitsProvider] をまるごと。
Map<String, PlaceVisit> watchPlaceVisits(WidgetRef ref) =>
    ref.watch(placeVisitsProvider(dateOnly(ref.watch(clockProvider)())));
