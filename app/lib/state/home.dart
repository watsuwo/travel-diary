// 02 ホームに出すもの ([HomeView]) を、アプリのデータと端末ごとの記録 (閉じた案内) から作る。
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/hint_store.dart';
import '../domain/home_view.dart';
import '../domain/models.dart';
import 'app_controller.dart';
import 'place_visits.dart';

/// 閉じた案内の名前 (端末に記録する)。変えると、閉じた案内がまた出る。
const birthdayPromptHint = 'birthdayPrompt';

/// 「あなたの写真も足す？」を閉じた・足した思い出。
String addPhotosHint(String memoryId) => 'addPhotos.$memoryId';

/// 今日の日付ごとの、ホームに出すもの。アプリのデータか閉じた案内が変わると作り直す。
final homeViewProvider = Provider.autoDispose.family<HomeView, DateTime>((
  ref,
  today,
) {
  final data = ref.watch(appControllerProvider).requireValue;
  ref.watch(dismissedHintsProvider); // 閉じたらすぐ消す
  final hints = ref.read(dismissedHintsProvider.notifier);
  return homeView(
    data,
    today,
    skipped: ref.watch(skippedPlanIdsProvider),
    photosDismissed: {
      for (final m in data.memories)
        if (hints.isDismissed(addPhotosHint(m.id))) m.id,
    },
    birthdayPromptDismissed: hints.isDismissed(birthdayPromptHint),
  );
});

/// 今日の [homeViewProvider]。
HomeView watchHomeView(WidgetRef ref) =>
    ref.watch(homeViewProvider(dateOnly(ref.watch(clockProvider)())));
