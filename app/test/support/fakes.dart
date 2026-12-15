// テストの共通部分: メモリの中に保存する AppRepository、日付を固定したアプリ、偽物の本人確認。
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/map_links.dart';
import 'package:odekake_techo/data/nearby_places.dart';
import 'package:odekake_techo/data/place_search.dart';
import 'package:odekake_techo/data/photo_picker.dart';
import 'package:odekake_techo/data/share_files.dart';
import 'package:odekake_techo/data/app_lock_store.dart';
import 'package:odekake_techo/data/app_repository.dart';
import 'package:odekake_techo/data/authenticator.dart';
import 'package:odekake_techo/data/calendar_file_picker.dart';
import 'package:odekake_techo/data/calendar_sync_store.dart';
import 'package:odekake_techo/data/plan_sync_store.dart';
import 'package:odekake_techo/data/device_calendar_source.dart';
import 'package:odekake_techo/data/event_service.dart';
import 'package:odekake_techo/data/hint_store.dart';
import 'package:odekake_techo/data/list_settings_store.dart';
import 'package:odekake_techo/data/notification_service.dart';
import 'package:odekake_techo/data/photo_key_store.dart';
import 'package:odekake_techo/data/photo_library.dart';
import 'package:odekake_techo/domain/photo_candidates.dart';
import 'package:odekake_techo/data/notification_settings_store.dart';
import 'package:odekake_techo/domain/busy_days.dart';
import 'package:odekake_techo/domain/events.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/plan_import.dart';
import 'package:odekake_techo/state/app_controller.dart';
import 'package:odekake_techo/state/app_lock_controller.dart';
import 'package:odekake_techo/ui/app.dart';
import 'package:odekake_techo/ui/map_view.dart';

class MemoryAppRepository extends WholeAppRepository {
  MemoryAppRepository([this.data, this.joinPairCall]);

  AppData? data;
  var saves = 0;

  /// 招待コードでの参加を試すときに渡す (渡さなければ、サーバーにつないでいない版と同じ)。
  final Future<void> Function(String code, String myName)? joinPairCall;

  @override
  bool get canJoinByCode => joinPairCall != null;

  /// サーバーに届くか ([reachServer] の答え)。届かない場合を試すときは false にする。
  bool reachable = true;

  @override
  Future<bool> reachServer() async => reachable;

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

/// [d] のペアを、イベントの都道府県 [region] を選んだものにする。
AppData withEventRegion(AppData d, String? region) => d.copyWith(
  pair: Pair.fromJson({...d.pair!.toJson(), 'eventRegion': region}),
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
  FakeCalendarFilePicker? calendarFile,
  MemoryCalendarSyncStore? calendarSync,
  MemoryPlanSyncStore? planSync,
  MemoryHintStore? hints,
  MemoryListSettingsStore? listSettings,
  List<List<String>>? shared,
  MemoryNotificationSettingsStore? notificationSettings,
  FakeNotificationService? notifications,
  FakePhotoLibrary? photoLibrary,
  MemoryPhotoKeyStore? photoKeys,
  PhotoStore? photoStore,
  List<int?>? pickLimits,
  MapViewBuilder? mapView,
  FakeEventService? events,
  PlaceSearch? placeSearch,
  PlaceAreaLookup? placeAreaLookup,
  NearbyPlaceSearch? nearbySearch,
  List<({MapTarget target, bool route})>? openedMaps,
}) => [
  appRepositoryProvider.overrideWithValue(repo),
  photoKeyStoreProvider.overrideWithValue(photoKeys ?? MemoryPhotoKeyStore()),
  photoStoreProvider.overrideWithValue(
    photoStore ??
        LocalPhotoStore(
          photoRoot ?? Directory.systemTemp.createTempSync('photos'),
        ),
  ),
  clockProvider.overrideWithValue(clock ?? () => now ?? fixedToday),
  // 上限を守らない選ぶ画面 (Android の古いもの) と同じく、渡された上限は記録するだけ
  photoPickerProvider.overrideWithValue(({int? limit}) async {
    pickLimits?.add(limit);
    return pickedPhotos;
  }),
  appLockStoreProvider.overrideWithValue(lockStore ?? MemoryAppLockStore()),
  authenticatorProvider.overrideWithValue(authenticator ?? FakeAuthenticator()),
  exportDirectoryProvider.overrideWithValue(
    () async => exportRoot ?? Directory.systemTemp.createTempSync('export'),
  ),
  calendarSourceProvider.overrideWithValue(calendar ?? FakeCalendarSource()),
  calendarFilePickerProvider.overrideWithValue(
    calendarFile ?? FakeCalendarFilePicker(),
  ),
  calendarSyncStoreProvider.overrideWithValue(
    calendarSync ?? MemoryCalendarSyncStore(),
  ),
  planSyncStoreProvider.overrideWithValue(planSync ?? MemoryPlanSyncStore()),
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
  // 近くの施設の検索も端末の機能 (MapKit) なので、渡さなければ何も見つからないことにする
  nearbyPlaceSearchProvider.overrideWithValue(nearbySearch ?? noNearbyPlaces),
  // 逆の住所検索 (位置から地域) も端末の機能なので、渡さなければ何も見つからないことにする
  placeAreaLookupProvider.overrideWithValue(
    placeAreaLookup ?? (_, _) async => null,
  ),
  // 地図のアプリは開かずに、開こうとした先を openedMaps に記録する
  mapOpenerProvider.overrideWithValue(
    (target, {route = false}) async =>
        openedMaps?.add((target: target, route: route)),
  ),
  // イベントは、渡さなければ使えない版 (Firebase につないでいない) と同じにする
  eventServiceProvider.overrideWithValue(events),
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
    Map<String, List<ExternalEvent>>? importable,
  }) : events = events ?? {},
       importable = importable ?? {};

  /// 読む許可があるか。
  bool access;

  /// 許可を求めたら許可されるか。
  bool grant;
  List<DeviceCalendarInfo> list;

  /// カレンダーの id → 予定。
  Map<String, List<CalendarSpan>> events;
  var requests = 0;
  var settingsOpened = 0;

  /// カレンダーの id → 予定の取り込みに出す予定。
  Map<String, List<ExternalEvent>> importable;

  /// spans を読んだときのカレンダー (読んだ順)。
  final read = <List<String>>[];

  /// importEvents を読んだときのカレンダー (読んだ順)。
  final importRead = <List<String>>[];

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

  @override
  Future<List<ExternalEvent>> importEvents(
    DateTime from,
    DateTime to, {
    required List<String> calendarIds,
  }) async {
    importRead.add([...calendarIds]..sort());
    return [for (final id in calendarIds) ...?importable[id]];
  }
}

/// 選ぶファイルの中身を決めておける、予定の取り込みのファイル選び。[text] が null なら選ばなかったことにする。
class FakeCalendarFilePicker implements CalendarFilePicker {
  FakeCalendarFilePicker([this.text, this.error]);

  String? text;

  /// 投げる例外 (大きすぎるファイルなど)。
  Exception? error;
  var picks = 0;

  @override
  Future<String?> pick() async {
    picks++;
    if (error case final e?) throw e;
    return text;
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

  /// unregister を呼んだ回数 (通知を受け取るをオフにした)。
  var unregistered = 0;

  @override
  Future<void> unregister() async => unregistered++;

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

  /// 保存を頼まれた写真の日時 ([saved] と同じ順)。
  final savedAt = <DateTime?>[];
  PhotoSaveResult saveResult = PhotoSaveResult.saved;

  /// 保存の結果を写真のパスで決める (なければ [saveResult])。
  PhotoSaveResult Function(String path)? resultFor;

  @override
  Future<PhotoSaveResult> saveImage(String path, {DateTime? takenAt}) async {
    saved.add(path);
    savedAt.add(takenAt);
    return resultFor?.call(path) ?? saveResult;
  }
}

/// イベントの偽物。[feeds] を変えると、画面に流れる (サーバーが一覧を作り直したのと同じ)。
/// 都道府県を選ぶと、[repo] のペアに書く (Firestore のペアの文書が変わったのと同じ)。
class FakeEventService implements EventService {
  FakeEventService({
    required this.repo,
    Map<String, EventFeed> feeds = const {},
  }) : _feeds = {...feeds};

  final MemoryAppRepository repo;
  final Map<String, EventFeed> _feeds;
  final _changes = StreamController<void>.broadcast(sync: true);

  /// 一覧を読めないことにする (12 イベントの一覧の「読み込めませんでした」)。
  Object? watchError;

  /// 次の書き込みを失敗させる。
  var failNext = false;

  final regionsSet = <String?>[];

  void setFeed(EventFeed feed) {
    _feeds[feed.regionId] = feed;
    _changes.add(null);
  }

  @override
  Future<List<EventRegion>> regions() async => [
    for (final f in _feeds.values)
      EventRegion(id: f.regionId, name: f.name, nameEn: f.nameEn),
  ];

  @override
  Stream<EventFeed?> watch(String regionId) async* {
    if (watchError case final e?) throw e;
    yield _feeds[regionId];
    await for (final _ in _changes.stream) {
      yield _feeds[regionId];
    }
  }

  @override
  Future<void> setRegion({
    required String pairId,
    required String? regionId,
  }) async {
    if (failNext) {
      failNext = false;
      throw const EventServiceException('unavailable');
    }
    regionsSet.add(regionId);
    final pair = (await repo.load())!.pair!;
    await repo.createPair(
      Pair.fromJson({...pair.toJson(), 'eventRegion': regionId}),
    );
  }
}

/// 東京都の一覧。[events] を渡さなければ、今週末 (fixedToday の週) に開く 1 件と、来週の 1 件。
EventFeed tokyoFeed([List<EventItem>? events]) => EventFeed(
  regionId: 'tokyo',
  name: '東京都',
  nameEn: 'Tokyo',
  events:
      events ??
      [
        testEvent('e1'),
        testEvent(
          'e2',
          startsOn: DateTime(2024, 5, 18),
          endsOn: DateTime(2024, 5, 19),
          genre: EventGenre.music,
        ),
      ],
);

/// テストのイベント。会期は、はじめは 2024-04-01〜2024-05-26 (fixedToday は 2024-05-01 の水曜)。
EventItem testEvent(
  String id, {
  String? title,
  DateTime? startsOn,
  DateTime? endsOn,
  EventGenre? genre = EventGenre.art,
  DateTime? addedOn,
  Set<DateTime> closedDates = const {},
}) => EventItem(
  id: id,
  title: title ?? '企画展 $id',
  genre: genre,
  venueName: '汐見区立美術館',
  area: '江東区',
  startsOn: startsOn ?? DateTime(2024, 4, 1),
  endsOn: endsOn ?? DateTime(2024, 5, 26),
  closedDates: closedDates,
  priceText: '一般 1,200円',
  url: 'https://museum.example/$id',
  location: const PlaceLocation(35.68, 139.8),
  addedOn: addedOn,
);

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
