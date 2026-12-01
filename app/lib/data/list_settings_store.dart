// 一覧の並べ替えの選択。端末ごとの設定なので、ふたりで共有する AppData とは分けて持つ
// (docs/DESIGN.md「04 行きたい: 探す・絞り込む・並べ替える」。検索と絞り込みは覚えない)。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/list_filters.dart';

abstract interface class ListSettingsStore {
  PlaceSort get placeSort;
  Future<void> setPlaceSort(PlaceSort sort);

  MemorySort get memorySort;
  Future<void> setMemorySort(MemorySort sort);
}

class LocalListSettingsStore(final SharedPreferences _prefs)
    implements ListSettingsStore {
  static const _placeSort = 'list.placeSort.v1';
  static const _memorySort = 'list.memorySort.v1';

  @override
  PlaceSort get placeSort => PlaceSort.fromName(_prefs.getString(_placeSort));

  @override
  Future<void> setPlaceSort(PlaceSort sort) async {
    await _prefs.setString(_placeSort, sort.name);
  }

  @override
  MemorySort get memorySort =>
      MemorySort.fromName(_prefs.getString(_memorySort));

  @override
  Future<void> setMemorySort(MemorySort sort) async {
    await _prefs.setString(_memorySort, sort.name);
  }
}

/// テスト用。
class MemoryListSettingsStore implements ListSettingsStore {
  @override
  var placeSort = PlaceSort.newest;

  @override
  Future<void> setPlaceSort(PlaceSort sort) async => placeSort = sort;

  @override
  var memorySort = MemorySort.newest;

  @override
  Future<void> setMemorySort(MemorySort sort) async => memorySort = sort;
}

/// 保存先。main で上書きする。
final listSettingsStoreProvider = Provider<ListSettingsStore>(
  (ref) => throw UnimplementedError('main で listSettingsStoreProvider を上書きする'),
);
