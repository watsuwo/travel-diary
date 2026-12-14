// 予定の同期の設定と記録の保存先 (docs/DESIGN.md「07 予定の同期」)。同期はカレンダーを持っている人の端末だけで動くので、
// 端末ごとに持ち、サーバーには送らない (端末のカレンダーの ID を相手に渡さない)。
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/plan_sync.dart';

/// 予定の同期の設定と、写した予定の記録。
@immutable
class PlanSyncState {
  const PlanSyncState({
    this.calendarIds = const {},
    this.links = const {},
    this.ignored = const {},
  });

  /// 同期するカレンダー。空なら同期しない (はじめは何も選ばない)。
  final Set<String> calendarIds;

  /// 元の予定の id → 写した予定。
  final Map<String, SyncLink> links;

  /// もう写さない元の予定 (アプリで消した予定)。
  final Set<String> ignored;

  bool get enabled => calendarIds.isNotEmpty;

  /// この端末で、端末のカレンダーから写している予定か。
  bool isSynced(String planId) => links.values.any((l) => l.planId == planId);

  PlanSyncState copyWith({
    Set<String>? calendarIds,
    Map<String, SyncLink>? links,
    Set<String>? ignored,
  }) => PlanSyncState(
    calendarIds: calendarIds ?? this.calendarIds,
    links: links ?? this.links,
    ignored: ignored ?? this.ignored,
  );

  Map<String, Object?> toJson() => {
    'calendarIds': calendarIds.toList()..sort(),
    'links': {for (final e in links.entries) e.key: e.value.toJson()},
    'ignored': ignored.toList()..sort(),
  };

  /// 読めないところは空にする (壊れた記録で同期が止まらないように)。
  factory PlanSyncState.fromJson(Object? j) {
    if (j is! Map) return const PlanSyncState();
    List<String> strings(Object? v) =>
        v is List ? v.whereType<String>().toList() : const [];
    final links = <String, SyncLink>{};
    if (j['links'] case final Map<Object?, Object?> m) {
      for (final MapEntry(:key, :value) in m.entries) {
        if (key is String) {
          if (SyncLink.fromJson(value) case final link?) links[key] = link;
        }
      }
    }
    return PlanSyncState(
      calendarIds: strings(j['calendarIds']).toSet(),
      links: links,
      ignored: strings(j['ignored']).toSet(),
    );
  }
}

abstract interface class PlanSyncStore {
  PlanSyncState load();

  Future<void> save(PlanSyncState state);
}

class LocalPlanSyncStore(final SharedPreferences _prefs)
    implements PlanSyncStore {
  /// 保存のキー。変えると設定と記録が消える (pr-review 2.2)。
  static const key = 'settings.planSync.v1';

  @override
  PlanSyncState load() {
    final raw = _prefs.getString(key);
    if (raw == null) return const PlanSyncState();
    try {
      return PlanSyncState.fromJson(jsonDecode(raw));
    } on FormatException {
      return const PlanSyncState();
    }
  }

  @override
  Future<void> save(PlanSyncState state) =>
      _prefs.setString(key, jsonEncode(state.toJson()));
}

/// テスト用。
class MemoryPlanSyncStore implements PlanSyncStore {
  MemoryPlanSyncStore([this.state = const PlanSyncState()]);

  PlanSyncState state;

  @override
  PlanSyncState load() => state;

  @override
  Future<void> save(PlanSyncState state) async => this.state = state;
}

/// 保存先。main で上書きする。
final planSyncStoreProvider = Provider<PlanSyncStore>(
  (ref) => throw UnimplementedError('main で planSyncStoreProvider を上書きする'),
);
