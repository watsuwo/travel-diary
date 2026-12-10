// イベントの一覧の読み書き (docs/DESIGN.md の「イベント」)。Firebase につないだ版だけで使う。
// 一覧はサーバーが作り、アプリは読むだけ (firebase/firestore.rules の eventFeeds)。
// 受け取る都道府県はペアの文書 (pairs/{pairId}.eventRegion) に書く。Firebase の実装は firebase_event_service.dart。
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/events.dart';

abstract interface class EventService {
  /// 受け取れる都道府県 (一覧のあるもの)。
  Future<List<EventRegion>> regions();

  /// [regionId] の一覧。変わるたびに流れる。一覧がなければ null。
  Stream<EventFeed?> watch(String regionId);

  /// ペアの受け取る都道府県を変える。null なら受け取らない。
  Future<void> setRegion({required String pairId, required String? regionId});
}

/// 読めなかった・書けなかったとき。
class const EventServiceException(final Object cause) implements Exception {
  @override
  String toString() => 'EventServiceException($cause)';
}

/// イベント。Firebase につないでいない版は null (ホームの節も設定も出さない)。
final eventServiceProvider = Provider<EventService?>((ref) => null);
