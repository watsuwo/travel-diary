// テストの共通部分: メモリの中に保存する AppRepository、日付を固定したアプリ、偽物の本人確認。
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/place_search.dart';
import 'package:odekake_techo/data/app_lock_store.dart';
import 'package:odekake_techo/data/app_repository.dart';
import 'package:odekake_techo/data/authenticator.dart';
import 'package:odekake_techo/data/calendar_sync_store.dart';
import 'package:odekake_techo/data/device_calendar_source.dart';
import 'package:odekake_techo/data/hint_store.dart';
import 'package:odekake_techo/data/list_settings_store.dart';
import 'package:odekake_techo/data/notification_service.dart';
import 'package:odekake_techo/data/photo_key_store.dart';
import 'package:odekake_techo/data/photo_library.dart';
import 'package:odekake_techo/domain/photo_candidates.dart';
import 'package:odekake_techo/data/notification_settings_store.dart';
import 'package:odekake_techo/domain/busy_days.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/data/weekend_service.dart';
import 'package:odekake_techo/domain/weekend.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/state/app_controller.dart';
import 'package:odekake_techo/state/app_lock_controller.dart';
import 'package:odekake_techo/ui/app.dart';
import 'package:odekake_techo/ui/make_memory_screen.dart';
import 'package:odekake_techo/ui/map_view.dart';
import 'package:odekake_techo/ui/unpair_screen.dart';

class MemoryAppRepository extends WholeAppRepository {
  MemoryAppRepository([this.data, this.joinPairCall]);

  AppData? data;
  var saves = 0;

  /// 招待コードでの参加を試すときに渡す (渡さなければ、サーバーにつないでいない版と同じ)。
  final Future<void> Function(String code, String myName)? joinPairCall;

  @override
  bool get canJoinByCode => joinPairCall != null;

  @override
  Future<void> joinPair({required String code, required String myName}) =>
      joinPairCall == null
      ? super.joinPair(code: code, myName: myName)
      : joinPairCall!(code, myName);

  @override
  Future<AppData?> load() async => data;

  @override
  Future<void> save(AppData data) async {
    this.data = data;
    saves++;
  }
}

class MemoryAppLockStore implements AppLockStore {
  MemoryAppLockStore([this.enabled = false]);

  bool enabled;

  @override
  bool load() => enabled;

  @override
  Future<void> save(bool enabled) async => this.enabled = enabled;
}

/// 結果を決めておける本人確認。
class FakeAuthenticator implements Authenticator {
  FakeAuthenticator({this.available = true, this.result = AuthResult.success});

  bool available;
  AuthResult result;
  var calls = 0;

  /// 本人確認の画面に出すよう渡された理由 (呼ばれた順)。
  final reasons = <String>[];

  @override
  Future<bool> canAuthenticate() async => available;

  @override
  Future<AuthResult> authenticate(String reason) async {
    calls++;
    reasons.add(reason);
    return result;
  }
}

/// 2024-05-01 (水) 10:00 に固定した時計。
final fixedToday = DateTime(2024, 5, 1, 10);

/// さき (uid: me) が 2024-04-01 から付き合っているペア。partner を付けると 2 人そろう。
AppData seededData({bool withPartner = false}) => AppData(
  uid: 'me',
  pair: Pair(
    id: 'pair',
    members: ['me', if (withPartner) 'you'],
    names: {'me': 'さき', if (withPartner) 'you': 'けんた'},
    startedOn: DateTime(2024, 4, 1),
    inviteCode: 'ABC234',
  ),
);

List<Override> testOverrides({
  required AppRepository repo,
  DateTime? now,
  Directory? photoRoot,
  List<String> pickedPhotos = const [],
  DateTime Function()? clock,
  MemoryAppLockStore? lockStore,
  FakeAuthenticator? authenticator,
  Directory? exportRoot,
  FakeCalendarSource? calendar,
  MemoryCalendarSyncStore? calendarSync,
  MemoryHintStore? hints,
  MemoryListSettingsStore? listSettings,
  List<List<String>>? shared,
  MemoryNotificationSettingsStore? notificationSettings,
  FakeNotificationService? notifications,
  FakePhotoLibrary? photoLibrary,
  MemoryPhotoKeyStore? photoKeys,
  MapViewBuilder? mapView,
  FakeWeekendService? weekend,
  PlaceSearch? placeSearch,
  PlaceAreaLookup? placeAreaLookup,
}) => [
  appRepositoryProvider.overrideWithValue(repo),
  photoKeyStoreProvider.overrideWithValue(photoKeys ?? MemoryPhotoKeyStore()),
  photoStoreProvider.overrideWithValue(
    LocalPhotoStore(photoRoot ?? Directory.systemTemp.createTempSync('photos')),
  ),
  clockProvider.overrideWithValue(clock ?? () => now ?? fixedToday),
  photoPickerProvider.overrideWithValue(() async => pickedPhotos),
  appLockStoreProvider.overrideWithValue(lockStore ?? MemoryAppLockStore()),
  authenticatorProvider.overrideWithValue(authenticator ?? FakeAuthenticator()),
  exportDirectoryProvider.overrideWithValue(
    () async => exportRoot ?? Directory.systemTemp.createTempSync('export'),
  ),
  calendarSourceProvider.overrideWithValue(calendar ?? FakeCalendarSource()),
  calendarSyncStoreProvider.overrideWithValue(
    calendarSync ?? MemoryCalendarSyncStore(),
  ),
  hintStoreProvider.overrideWithValue(hints ?? MemoryHintStore()),
  listSettingsStoreProvider.overrideWithValue(
    listSettings ?? MemoryListSettingsStore(),
  ),
  notificationSettingsStoreProvider.overrideWithValue(
    notificationSettings ?? MemoryNotificationSettingsStore(),
  ),
  // 通知は、渡さなければ使えない版 (Firebase につないでいない) と同じにする
  notificationServiceProvider.overrideWithValue(
    notifications ?? const NoNotificationService(),
  ),
  // 写真の候補は、渡さなければ出せない端末 (Android) と同じにする
  photoLibraryProvider.overrideWithValue(
    photoLibrary ?? FakePhotoLibrary(supported: false),
  ),
  // 地図はネイティブの部品なので、代わりの部品を出す
  mapViewBuilderProvider.overrideWithValue(
    mapView ?? (c) => FakeMapView(config: c),
  ),
  // 地図の検索は端末の機能なので、渡さなければ何も見つからないことにする
  placeSearchProvider.overrideWithValue(
    placeSearch ?? (_, _) async => const [],
  ),
  // 逆の住所検索 (位置から地域) も端末の機能なので、渡さなければ何も見つからないことにする
  placeAreaLookupProvider.overrideWithValue(
    placeAreaLookup ?? (_, _) async => null,
  ),
  // 週末の案は、渡さなければ使えない版 (Firebase につないでいない) と同じにする
  weekendServiceProvider.overrideWithValue(weekend),
  // 共有シートは開かずに、渡したファイルを shared に記録する
  shareFilesProvider.overrideWithValue(
    (paths, origin) async => shared?.add(paths),
  ),
];

/// テストのアプリ。端末 (テストの既定は en-US・CI のエミュレーターも英語) の言語によらず、
/// 既定では日本語で出す。英語の画面を確かめるときは locale に Locale('en') を渡す。
Widget testApp(
  List<Override> overrides, {
  Locale locale = const Locale('ja'),
}) => ProviderScope(
  overrides: overrides,
  child: OdekakeApp(locale: locale),
);

/// テスト用の地図。ピンをボタンとして並べ (押すと onPinTap)、
/// 「地図を押す」ボタン (map.tap) で [fakeMapTapLocation] を押したことにする。
class FakeMapView extends StatelessWidget {
  const FakeMapView({super.key, required this.config});

  final MapViewConfig config;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final pin in config.pins)
        TextButton(
          key: Key('map.pin.${pin.id}'),
          onPressed: config.onPinTap == null
              ? null
              : () => config.onPinTap!(pin.id),
          child: Text('pin:${pin.title}'),
        ),
      if (config.onMapTap != null)
        TextButton(
          key: const Key('map.tap'),
          onPressed: () => config.onMapTap!(fakeMapTapLocation),
          child: const Text('tap map'),
        ),
    ],
  );
}

const fakeMapTapLocation = PlaceLocation(35.0, 139.0);

/// 中身を決めておける端末カレンダー。
class FakeCalendarSource implements CalendarSource {
  FakeCalendarSource({
    this.access = false,
    this.grant = true,
    this.list = const [
      DeviceCalendarInfo(id: 'home', name: 'ホーム'),
      DeviceCalendarInfo(id: 'holidays', name: '日本の祝日', readOnly: true),
    ],
    Map<String, List<CalendarSpan>>? events,
  }) : events = events ?? {};

  /// 読む許可があるか。
  bool access;

  /// 許可を求めたら許可されるか。
  bool grant;
  List<DeviceCalendarInfo> list;

  /// カレンダーの id → 予定。
  Map<String, List<CalendarSpan>> events;
  var requests = 0;
  var settingsOpened = 0;

  /// spans を読んだときのカレンダー (読んだ順)。
  final read = <List<String>>[];

  @override
  Future<bool> hasAccess() async => access;

  @override
  Future<bool> requestAccess() async {
    requests++;
    return access = grant;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<List<DeviceCalendarInfo>> calendars() async => list;

  @override
  Future<List<CalendarSpan>> spans(
    DateTime from,
    DateTime to, {
    required List<String> calendarIds,
  }) async {
    read.add([...calendarIds]..sort());
    return [for (final id in calendarIds) ...?events[id]];
  }
}

/// 許可の答えと、押された通知を決めておける通知。サーバーに写した設定を [registered] に残す。
class FakeNotificationService implements NotificationService {
  FakeNotificationService({
    this.current = NotificationPermission.notDetermined,
    this.answer = NotificationPermission.granted,
  });

  NotificationPermission current;

  /// 許可のダイアログで選ぶ答え。
  NotificationPermission answer;
  var requests = 0;

  /// register で写した設定 (時間帯は Asia/Tokyo とする)。
  final registered = <Map<String, Object?>>[];
  final _opened = StreamController<String>.broadcast();

  /// 通知を押したことにする。
  void open(String route) => _opened.add(route);

  @override
  Future<NotificationPermission> permission() async => current;

  @override
  Future<NotificationPermission> requestPermission() async {
    requests++;
    return current = answer;
  }

  @override
  Future<void> register(
    Map<String, Object?> Function(String timeZone) settings,
  ) async => registered.add(settings('Asia/Tokyo'));

  @override
  Stream<String> get openedRoutes => _opened.stream;
}

/// 中身を決めておける写真ライブラリ。[files] は写真の ID → 写真のファイルのパス。
class FakePhotoLibrary implements PhotoLibrary {
  FakePhotoLibrary({
    this.supported = true,
    this.access = PhotoAccess.granted,
    this.photos = const [],
    this.files = const {},
  });

  @override
  final bool supported;
  PhotoAccess access;
  List<PhotoCandidate> photos;
  Map<String, String> files;
  var requests = 0;
  var settingsOpened = 0;

  /// photosOn で聞かれた日。
  final asked = <DateTime>[];

  @override
  Future<PhotoAccess> requestAccess() async {
    requests++;
    return access;
  }

  @override
  Future<List<PhotoCandidate>> photosOn(DateTime day) async {
    asked.add(day);
    return [
      for (final p in photos)
        if (dateOnly(p.takenAt) == dateOnly(day)) p,
    ];
  }

  @override
  Future<Uint8List?> thumbnail(String id) async => null;

  @override
  Future<String?> filePath(String id) async => files[id];

  @override
  Future<void> openSettings() async => settingsOpened++;

  /// 保存を頼まれた写真のパス。
  final saved = <String>[];
  PhotoSaveResult saveResult = PhotoSaveResult.saved;

  @override
  Future<PhotoSaveResult> saveImage(String path) async {
    saved.add(path);
    return saveResult;
  }
}

/// 週末の案の偽物。[state] を変えると、画面に流れる (サーバーが案を書き換えたのと同じ)。
/// 呼ばれた操作を記録し、[accept]・[skip] などはサーバーと同じように [state] を変える。
class FakeWeekendService implements WeekendService {
  FakeWeekendService({
    this._state = const WeekendState(),
    this.stations = const [],
  });

  WeekendState _state;
  final List<Station> stations;
  final _changes = StreamController<WeekendState>.broadcast(sync: true);

  /// 読めないことにする (12 週末の案の「読み込めませんでした」)。
  Object? watchError;

  /// 次の操作を、このエラーで失敗させる。
  WeekendError? failNext;

  /// 別の案を見たときの結果。
  SkipOutcome skipOutcome = SkipOutcome.changed;

  final accepted = <String>[];
  final skipped = <({String weekId, SkipReason? reason})>[];
  final saved = <({String stationId, List<Genre> genres})>[];
  var stops = 0;

  WeekendState get state => _state;
  set state(WeekendState next) {
    _state = next;
    _changes.add(next);
  }

  void _maybeFail() {
    final e = failNext;
    if (e == null) return;
    failNext = null;
    throw WeekendException(e);
  }

  @override
  Stream<WeekendState> watch({
    required String pairId,
    required String weekId,
  }) async* {
    if (watchError case final e?) throw e;
    yield _state;
    yield* _changes.stream;
  }

  @override
  Future<List<Station>> searchStations(String query) async {
    _maybeFail();
    return [
      for (final s in stations)
        if (s.name.startsWith(query) || s.kana.startsWith(query)) s,
    ];
  }

  @override
  Future<bool> saveSettings({
    required String stationId,
    required List<Genre> genres,
  }) async {
    _maybeFail();
    saved.add((stationId: stationId, genres: genres));
    return true;
  }

  @override
  Future<void> stop() async {
    _maybeFail();
    stops++;
  }

  @override
  Future<SkipOutcome> skip({required String weekId, SkipReason? reason}) async {
    _maybeFail();
    skipped.add((weekId: weekId, reason: reason));
    return skipOutcome;
  }

  @override
  Future<void> accept({required String weekId}) async {
    _maybeFail();
    accepted.add(weekId);
  }
}

/// 日付を回して選ぶシート (pickDateWheel) で、[date] にして「この日にする」を押す。省略したらはじめの日のまま。
Future<void> chooseWheelDate(WidgetTester t, [DateTime? date]) async {
  // 日を渡さなければ、ホイールを回して元の日に戻したことにする
  // (誕生日のように、回すまで「完了」を押せないシートがある)
  final wheel = t.widget<CupertinoDatePicker>(
    find.byKey(const Key('date.wheel')),
  );
  wheel.onDateTimeChanged(date ?? wheel.initialDateTime);
  await t.pump();
  await t.tap(find.byKey(const Key('date.done')));
  await t.pumpAndSettle();
}

/// 行きたい場所を選ぶ欄 ([keyPrefix].place) を開き、[ids] の行を押して (チェックを付け外しして) 決める。
Future<void> pickPlaces(
  WidgetTester t,
  String keyPrefix,
  List<String> ids,
) async {
  final field = find.byKey(Key('$keyPrefix.place'));
  await t.ensureVisible(field);
  await t.pumpAndSettle();
  await t.tap(field);
  await t.pumpAndSettle();
  for (final id in ids) {
    await t.tap(find.byKey(Key('place.pick.$id')));
    await t.pump();
  }
  await t.tap(find.byKey(const Key('place.pick.done')));
  await t.pumpAndSettle();
}
