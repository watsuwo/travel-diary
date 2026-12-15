// 画面を下に引っ張って更新する (docs/DESIGN.md「引っ張って更新」)。
// 行きたい場所・予定・思い出などは、サーバーの変更が購読で自動で届くので、読み直す必要はない。
// 引っ張ったときにするのは、自動では起きないことだけ: 端末カレンダーの読み直し、写真の上げ直しと取り直し、
// 読み込めなかったイベントの読み直し、サーバーに届くかの確認。
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_controller.dart';
import 'calendar_sync_controller.dart';
import 'event_controller.dart';
import 'plan_sync_controller.dart';

/// 開けなかった写真を取り直す合図。引っ張って更新するたびに 1 つ増える。
/// MemoryPhoto は、これが変わったら、開けなかった写真だけを取り直す。
final photoRetryProvider = NotifierProvider<PhotoRetry, int>(PhotoRetry.new);

class PhotoRetry extends Notifier<int> {
  @override
  int build() => 0;

  void retry() => state++;
}

/// 引っ張って更新したときの処理。サーバーに届かなければ false。
Future<bool> refreshAll(WidgetRef ref) async {
  ref.read(photoRetryProvider.notifier).retry();
  if (ref.read(eventFeedProvider).hasError) ref.invalidate(eventFeedProvider);
  // 写真を上げ直すのは時間がかかることがあるので、待たない (上げ終わると、相手の端末で見えるようになる)
  unawaited(ref.read(photoStoreProvider).retryUploads());
  final results = await Future.wait([
    ref.read(appRepositoryProvider).reachServer(),
    // 端末カレンダーが読めなくても、更新の印は止める (次に開いたときに読み直す)
    ref
        .read(calendarSyncProvider.notifier)
        .sync()
        .then((_) => true, onError: (_) => true),
    ref
        .read(planSyncProvider.notifier)
        .sync()
        .then((_) => true, onError: (_) => true),
  ]);
  return results.first;
}
