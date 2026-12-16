// 行きたい場所に「行った」か・次の予定はいつか。どの画面もここの値を使う (画面ごとに求めると、ずれる)。
// 「行かなかった」を押した予定は、予定の skipped (ふたりで共有) から求める。
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/hint_store.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import 'app_controller.dart';

/// 2026-12-16 より前に「行かなかった」を押した予定の、閉じた案内の名前 (押した端末だけの記録)。
/// 今は予定の skipped に書く。前の記録は [skippedPlanIdsProvider] が見つけたら予定に書き写す (記録は消さない)。
String skipMemoryHint(String planId) => 'skipMemory.$planId';

/// 「行かなかった」の予定の ID (ふたりで共有する予定の skipped)。
final skippedPlanIdsProvider = Provider<Set<String>>((ref) {
  ref.watch(dismissedHintsProvider);
  final plans =
      ref.watch(appControllerProvider.select((s) => s.value?.plans)) ??
      const [];
  final hints = ref.read(dismissedHintsProvider.notifier);
  // 前の版でこの端末だけに記録した分を、予定に書き写す (相手にも分かるように)
  final local = [
    for (final p in plans)
      if (!p.skipped && hints.isDismissed(skipMemoryHint(p.id))) p.id,
  ];
  if (local.isNotEmpty) {
    Future.microtask(() async {
      final controller = ref.read(appControllerProvider.notifier);
      for (final id in local) {
        try {
          await controller.setPlanSkipped(id);
        } on Object {
          // 書けなければ次に開いたときにまた書く。それまではこの端末の記録で出す
        }
      }
    });
  }
  return {
    for (final p in plans)
      if (p.skipped) p.id,
    ...local,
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
