// 画面カタログの撮影 (このフォルダの *_test.dart) の共通部分。
// 画面の見た目 (色・形・アイコン・部品の種類) を作り替えても動くよう、Key・表示される文字・ツールチップで探す。
//
// 1 つの ID (A01, H01 ...) を 1 つのテストにして、撮った画像は `<ID>.png` で書き出す。
// 実行のしかたは同じフォルダの README.md。
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/data/account_service.dart';
import 'package:odekake_techo/data/hint_store.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/photo_candidates.dart';
import 'package:odekake_techo/ui/map_view.dart';

import '../../test/support/fakes.dart';

/// 撮るときの「いま」。木曜の 10 時 (今週末の土曜は 11/28)。
final catalogNow = DateTime(2026, 11, 26, 10);

DateTime ago(int days) => catalogNow.subtract(Duration(days: days));

/// 空・海・日の簡単な絵を、写真の代わりに作る。
Future<void> paintPhoto(File file, int seed) async {
  await file.create(recursive: true);
  await file.writeAsBytes(await paintPhotoBytes(seed));
}

Future<Uint8List> paintPhotoBytes(int seed) async {
  final palettes = [
    [const Color(0xFF8EC5E8), const Color(0xFFF7E6D2), const Color(0xFF2F6F8F)],
    [const Color(0xFFF2B07A), const Color(0xFFF7D9B5), const Color(0xFF6B4E3D)],
    [const Color(0xFF3B3F6B), const Color(0xFFB5553E), const Color(0xFF1E2238)],
    [const Color(0xFFB9D8B0), const Color(0xFFEFF3E0), const Color(0xFF4E7A4A)],
    [const Color(0xFFE8C8D0), const Color(0xFFFBF8F1), const Color(0xFF8A6A5A)],
  ];
  final c = palettes[seed % palettes.length];
  const w = 600.0, h = 800.0;
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, h), [
        c[0],
        c[1],
      ]),
  );
  final r = math.Random(seed);
  canvas.drawCircle(
    Offset(130 + r.nextDouble() * 330, 200 + r.nextDouble() * 130),
    60,
    Paint()..color = const Color(0xFFFFF4D6).withValues(alpha: 0.9),
  );
  final ground = Path()..moveTo(0, h * 0.68);
  for (var x = 0.0; x <= w; x += 100) {
    ground.lineTo(x, h * (0.6 + r.nextDouble() * 0.12));
  }
  ground
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  canvas.drawPath(ground, Paint()..color = c[2]);
  final image = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

// ───────────────────────── 見本のデータ ─────────────────────────

Pair catalogPair({bool partner = true}) => Pair(
  id: 'pair',
  members: ['me', if (partner) 'you'],
  names: {'me': 'さき', if (partner) 'you': 'けんた'},
  startedOn: DateTime(2025, 4, 12),
  inviteCode: 'ABC234',
);

Place _place(
  String id,
  String name,
  PlaceTag? tag,
  String by,
  int daysAgo,
  double? lat,
  double? lng, {
  String address = '',
  String url = '',
  PlaceArea? area,
}) => Place(
  updatedAt: ago(daysAgo),
  id: id,
  name: name,
  tag: tag,
  addedBy: by,
  createdAt: ago(daysAgo),
  location: lat == null ? null : PlaceLocation(lat, lng!),
  address: address,
  url: url,
  area: area,
);

/// 行きたい場所。[untaggedCafe] なら「海辺のカフェ」のタグを外す。[unplaced] なら位置のない場所を足す。
List<Place> catalogPlaces({
  bool untaggedCafe = false,
  bool unplaced = true,
  bool byPartnerRecent = true,
}) => [
  _place(
    'cafe',
    '海辺のカフェ',
    untaggedCafe ? null : PlaceTag.food,
    'you',
    1,
    35.3072,
    139.5000,
    address: '神奈川県藤沢市',
    url: 'https://www.example.com/umibe-cafe',
    area: const PlaceArea(prefecture: '神奈川県', city: '藤沢市'),
  ),
  _place(
    'books',
    '谷中の古書店',
    PlaceTag.shop,
    'you',
    4,
    35.7262,
    139.7666,
    area: const PlaceArea(prefecture: '東京都', city: '台東区'),
  ),
  if (unplaced)
    _place('bakery', '商店街のパン屋', PlaceTag.food, 'me', 12, null, null),
  _place(
    'hakone',
    '箱根の温泉宿',
    PlaceTag.trip,
    'me',
    30,
    35.2324,
    139.1069,
    area: const PlaceArea(prefecture: '神奈川県', city: '足柄下郡箱根町'),
  ),
  _place(
    'kamakura',
    '鎌倉の大仏',
    PlaceTag.sightseeing,
    'me',
    60,
    35.3167,
    139.5358,
    area: const PlaceArea(prefecture: '神奈川県', city: '鎌倉市'),
  ),
  _place(
    'curry',
    '下北沢のカレー',
    PlaceTag.food,
    'you',
    90,
    35.6613,
    139.6680,
    area: const PlaceArea(prefecture: '東京都', city: '世田谷区'),
  ),
  _place(
    'aquarium',
    '江の島の水族館',
    PlaceTag.sightseeing,
    'me',
    80,
    35.3086,
    139.4807,
    area: const PlaceArea(prefecture: '神奈川県', city: '藤沢市'),
  ),
  _place(
    'takao',
    '高尾山',
    PlaceTag.nature,
    'you',
    400,
    35.6251,
    139.2436,
    area: const PlaceArea(prefecture: '東京都', city: '八王子市'),
  ),
];

Plan catalogPlan(
  String id,
  String title,
  DateTime date, {
  String by = 'me',
  List<String> placeIds = const [],
  String? startTime,
  String memo = '',
}) => Plan(
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  id: id,
  title: title,
  date: date,
  createdBy: by,
  placeIds: placeIds,
  startTime: startTime,
  memo: memo,
);

List<Plan> catalogPlans() => [
  catalogPlan(
    'p1',
    '鎌倉の大仏',
    DateTime(2026, 12, 6),
    placeIds: ['kamakura'],
    startTime: '10:00',
    memo: '10時に北鎌倉駅の改札で待ち合わせ。\n帰りに小町通りでおやつ',
  ),
  catalogPlan(
    'p2',
    '箱根の温泉宿',
    DateTime(2026, 12, 19),
    by: 'you',
    placeIds: ['hakone'],
  ),
  // 過ぎたのに思い出にしていない予定 (ホームの「やること」)
  catalogPlan('p0', '谷中でさんぽ', DateTime(2026, 11, 15)),
];

Memory catalogMemory(
  String id,
  String title,
  DateTime date, {
  String by = 'me',
  List<String> placeIds = const [],
  int photos = 0,
  String? planId,
}) => Memory(
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  id: id,
  title: title,
  date: date,
  createdBy: by,
  placeIds: placeIds,
  planId: planId,
  photos: [for (var i = 1; i <= photos; i++) 'photos/$id/$i.png'],
);

List<Memory> catalogMemories() => [
  catalogMemory(
    'm6',
    '夕暮れの海辺を散歩',
    DateTime(2026, 11, 24),
    by: 'you',
    photos: 1,
  ),
  catalogMemory(
    'm1',
    '江の島の水族館',
    DateTime(2026, 11, 22),
    by: 'you',
    placeIds: ['aquarium'],
    photos: 3,
  ),
  catalogMemory(
    'm7',
    '水族館のイルカショー',
    DateTime(2026, 7, 20),
    placeIds: ['aquarium'],
    photos: 2,
  ),
  catalogMemory(
    'm2',
    '下北沢のカレー',
    DateTime(2026, 10, 3),
    placeIds: ['curry'],
    photos: 2,
  ),
  catalogMemory('m5', '雨の日の映画', DateTime(2026, 9, 14)),
  catalogMemory('m3', '花火大会', DateTime(2026, 8, 10), photos: 1),
  catalogMemory(
    'm4',
    '紅葉の高尾山',
    DateTime(2025, 11, 26),
    by: 'you',
    placeIds: ['takao'],
    photos: 2,
  ),
];

/// 自分の分の質問の答えが済んだ 2 問 (q001・q002)。今日の質問は q003。
({List<Answer> answers, Map<String, Map<String, DateTime>> progress})
catalogAnswers() {
  Answer a(String q, String uid, String text, DateTime at) =>
      Answer(questionId: q, uid: uid, text: text, answeredAt: at);
  return (
    answers: [
      a('q001', 'me', '鎌倉の海沿いのカフェ', DateTime(2026, 11, 20)),
      a('q001', 'you', '箱根の温泉', DateTime(2026, 11, 20)),
      a('q002', 'me', '朝ごはんをゆっくり食べる', DateTime(2026, 11, 23)),
      a('q002', 'you', '散歩しながら話す', DateTime(2026, 11, 23)),
    ],
    progress: {
      'q001': {'me': DateTime(2026, 11, 20), 'you': DateTime(2026, 11, 20)},
      'q002': {'me': DateTime(2026, 11, 23), 'you': DateTime(2026, 11, 23)},
    },
  );
}

/// ふたりそろった、ふつうの手帳 (ホームの面は次の予定、質問は q003)。
AppData catalogData({
  bool untaggedCafe = false,
  bool unplaced = true,
  bool answered = true,
  bool plans = true,
}) {
  final qa = catalogAnswers();
  return AppData(
    uid: 'me',
    pair: catalogPair(),
    places: catalogPlaces(untaggedCafe: untaggedCafe, unplaced: unplaced),
    plans: plans ? catalogPlans() : const [],
    memories: catalogMemories(),
    specialDays: [
      SpecialDay(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'b1',
        kind: SpecialDayKind.birthday,
        title: 'けんた',
        date: DateTime(1998, 12, 14),
        createdBy: 'you',
      ),
      SpecialDay(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'a1',
        kind: SpecialDayKind.other,
        title: '初めて会った日',
        date: DateTime(2025, 3, 8),
        createdBy: 'me',
      ),
    ],
    answers: answered ? qa.answers : const [],
    questionProgress: answered ? qa.progress : const {},
  );
}

/// 端末の写真ライブラリの偽物。縮小画像に見本の絵を返す。
class CatalogPhotoLibrary extends FakePhotoLibrary {
  CatalogPhotoLibrary({required super.photos, required this.thumbs});

  final Map<String, Uint8List> thumbs;

  @override
  Future<Uint8List?> thumbnail(String id) async => thumbs[id];
}

// ───────────────────────── 偽物のアカウント ─────────────────────────

/// 結果を決めておけるアカウント (test/ui/account_test.dart と同じ形)。
class CatalogAccount implements AccountService {
  CatalogAccount({bool signedIn = true, this.displayName = 'さき'})
    : uid = signedIn ? 'saki' : null {
    if (signedIn) {
      links.add(
        const AccountLink(AccountProvider.google, email: 'saki@example.com'),
      );
    }
  }

  @override
  final List<AccountProvider> available = const [
    AccountProvider.apple,
    AccountProvider.google,
  ];

  @override
  final String? displayName;

  @override
  final links = <AccountLink>[];

  String? uid;
  final _changes = StreamController<String?>.broadcast();

  @override
  Stream<String?> get uidChanges async* {
    yield uid;
    yield* _changes.stream;
  }

  @override
  Future<SignInOutcome> signInWith(AccountProvider provider) async {
    links.add(AccountLink(provider, email: 'saki@example.com'));
    uid = 'saki';
    _changes.add(uid);
    return SignInOutcome.signedIn;
  }

  @override
  Future<void> signOut() async {
    links.clear();
    uid = null;
    _changes.add(null);
  }

  @override
  Future<DeleteOutcome> deleteAccount() async {
    links.clear();
    uid = null;
    _changes.add(null);
    return DeleteOutcome.deleted;
  }
}

// ───────────────────────── 撮影の道具 ─────────────────────────

/// 1 つの画面 (ID) を撮るための道具。
class Cat {
  Cat(this.t, this.binding);

  final WidgetTester t;
  final IntegrationTestWidgetsFlutterBinding binding;

  Directory? photoRoot;
  late MemoryAppRepository repo;

  /// 暗いモードで撮る。pump の前に呼ぶ。
  void dark() {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  }

  /// 見本の写真を作る (思い出の photos が指すファイル)。
  Future<Directory> makePhotos(AppData data) async {
    final root = Directory.systemTemp.createTempSync('catalog');
    await t.runAsync(() async {
      var seed = 0;
      for (final m in data.memories) {
        for (final p in m.photos) {
          await paintPhoto(File('${root.path}/$p'), seed++);
        }
      }
    });
    return photoRoot = root;
  }

  /// アプリを開く。[data] がなければ、手帳がない (はじめて) 状態。
  Future<void> start({
    AppData? data,
    bool photos = true,
    List<Override> extra = const [],
    MemoryAppRepository? repository,
    bool realMap = true,
    FakeCalendarSource? calendar,
    FakeNotificationService? notifications,
    FakePhotoLibrary? photoLibrary,
    FakeEventService? events,
    CatalogAccount? account,
    MemoryAppLockStore? lockStore,
    MemoryHintStore? hints,
    FakeAuthenticator? authenticator,
    List<String> pickedPhotos = const [],
    List<Override> overrides = const [],
    PhotoStore Function(Directory root)? photoStore,
  }) async {
    repo = repository ?? MemoryAppRepository(data);
    final root = data != null && photos ? await makePhotos(data) : null;
    final base = testOverrides(
      repo: repo,
      now: catalogNow,
      photoRoot: root,
      photoStore: root != null ? photoStore?.call(root) : null,
      calendar: calendar,
      notifications: notifications,
      photoLibrary: photoLibrary,
      events: events,
      lockStore: lockStore,
      hints: hints,
      authenticator: authenticator,
      pickedPhotos: pickedPhotos,
      mapView: realMap && (Platform.isIOS || Platform.isAndroid)
          ? (c) => GoogleMapView(config: c)
          : null,
    );
    await t.pumpWidget(
      testApp([
        ...base,
        if (account != null) accountServiceProvider.overrideWithValue(account),
        ...extra,
        ...overrides,
      ]),
    );
    await settle();
  }

  /// 見本の写真の候補 (ID と撮った時刻)。縮小画像は見本の絵。
  Future<CatalogPhotoLibrary> photoLibrary(
    List<(String, DateTime)> items,
  ) async {
    final thumbs = <String, Uint8List>{};
    await t.runAsync(() async {
      for (final (i, item) in items.indexed) {
        thumbs[item.$1] = await paintPhotoBytes(i + 1);
      }
    });
    return CatalogPhotoLibrary(
      photos: [
        for (final (id, at) in items) PhotoCandidate(id: id, takenAt: at),
      ],
      thumbs: thumbs,
    );
  }

  // ── 待つ・撮る ──

  /// 動きが止まるまで待つ。止まらない動き (読み込みの輪など) があっても、5 秒で打ち切る。
  Future<void> settle({double seconds = 0}) async {
    try {
      await t.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
    } catch (_) {}
    for (var i = 0; i < seconds * 4; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
  }

  /// 撮る。名前は ID そのまま (`<ID>.png`)。[wait] は地図などが描き終わるまで待つ秒数。
  Future<void> shot(String id, {double wait = 0}) async {
    await settle(seconds: wait);
    await binding.takeScreenshot(id);
  }

  // ── 探す ──

  Finder key(String k) => find.byKey(Key(k));

  /// 下のタブのラベルの文字 (画面のいちばん下にあるもの)。
  Finder tabLabel(String label) {
    final all = find.text(label);
    final n = all.evaluate().length;
    if (n == 0) return all;
    var best = 0;
    var bestY = -1.0;
    for (var i = 0; i < n; i++) {
      final y = t.getCenter(all.at(i)).dy;
      if (y > bestY) {
        bestY = y;
        best = i;
      }
    }
    return all.at(best);
  }

  /// いまの画面でいちばん大きい縦のスクロール。
  Finder get mainScrollable {
    final all = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axis == Axis.vertical,
    );
    final n = all.evaluate().length;
    var best = 0;
    var bestArea = -1.0;
    for (var i = 0; i < n; i++) {
      final s = t.getSize(all.at(i));
      final a = s.width * s.height;
      if (a > bestArea) {
        bestArea = a;
        best = i;
      }
    }
    return all.at(best);
  }

  // ── 操作 ──

  /// 一覧は見えているところしか作らないので、[f] が見つかるまで、下へ・上へ送る。
  Future<void> reveal(Finder f) async {
    if (f.evaluate().isNotEmpty) return;
    for (final dy in [-400.0, 400.0]) {
      for (var i = 0; i < 14 && f.evaluate().isEmpty; i++) {
        try {
          await t.drag(mainScrollable, Offset(0, dy), warnIfMissed: false);
          await t.pump();
        } catch (_) {
          break;
        }
      }
      if (f.evaluate().isNotEmpty) return;
      for (var i = 0; i < 14; i++) {
        await t.drag(mainScrollable, Offset(0, -dy), warnIfMissed: false);
        await t.pump();
      }
    }
  }

  Future<void> tap(
    Finder f, {
    bool scroll = true,
    bool settleAfter = true,
  }) async {
    await reveal(f);
    expect(f, findsWidgets, reason: '押すものが見つからない: $f');
    if (scroll) {
      try {
        await t.ensureVisible(f.first);
        await t.pump();
      } catch (_) {}
    }
    await t.tap(f.first, warnIfMissed: false);
    if (settleAfter) await settle();
  }

  Future<void> tapKey(String k) => tap(key(k));

  /// 同じ Key が重なっているとき (シートの下の画面にもある) は、いちばん上のものを押す。
  Future<void> tapKeyLast(String k) => tap(key(k).last);

  /// 表示されている文字を押す。同じ文字が複数あれば [index] 番目。
  Future<void> tapText(String text, {int index = 0}) =>
      tap(find.text(text).at(index));

  Future<void> tapTab(String label) async {
    await t.tap(tabLabel(label));
    await settle();
  }

  /// ツールチップ (アクセシビリティの名前) で押す。
  Future<void> tapTooltip(String message) => tap(find.byTooltip(message));

  Future<void> enter(String k, String text) async {
    await t.enterText(key(k), text);
    await t.pump();
    await settle();
  }

  /// 戻る・シートやダイアログを閉じる (端末の戻る操作と同じ)。
  Future<void> back() async {
    await t.binding.handlePopRoute();
    await settle();
  }

  /// 押す前にまで、上に画面を重ねている分を全部閉じて、いちばん下の画面に戻る。
  Future<void> backToRoot() async {
    for (var i = 0; i < 6; i++) {
      await t.binding.handlePopRoute();
      await settle();
    }
  }

  /// [f] が画面の上から [alignment] (0 が上端・1 が下端) のところに来るまで送る。
  Future<void> scrollTo(Finder f, {double alignment = 0.0}) async {
    await reveal(f);
    expect(f, findsWidgets, reason: '送り先が見つからない: $f');
    final ctx = t.element(f.first);
    await Scrollable.ensureVisible(ctx, alignment: alignment);
    await settle();
  }

  /// いちばん下まで送る。
  Future<void> scrollToEnd() async {
    for (var i = 0; i < 3; i++) {
      await t.drag(mainScrollable, const Offset(0, -3000));
      await settle();
    }
  }

  Future<void> scrollToTop() async {
    for (var i = 0; i < 3; i++) {
      await t.drag(mainScrollable, const Offset(0, 3000));
      await settle();
    }
  }

  /// 日付のホイール (date.wheel) を回して、元の日のままにする (「回した」ことにして完了を押せるようにする)。
  Future<void> turnWheel([DateTime? to]) async {
    final wheel = t.widget<CupertinoDatePicker>(key('date.wheel'));
    wheel.onDateTimeChanged(to ?? wheel.initialDateTime);
    await t.pump();
    await settle();
  }
}

/// 1 つの ID を撮るテストを登録する。
/// 撮る画面の ID (`--dart-define=CATALOG_ONLY=H01,P01`)。空なら全部撮る。
const _only = String.fromEnvironment('CATALOG_ONLY');
final _onlyIds = {
  for (final id in _only.split(','))
    if (id.trim().isNotEmpty) id.trim(),
};

void catalogTest(
  IntegrationTestWidgetsFlutterBinding binding,
  String id,
  Future<void> Function(Cat c) body, {
  bool dark = false,
}) {
  if (_onlyIds.isNotEmpty && !_onlyIds.contains(id)) return;
  testWidgets(id, (t) async {
    final c = Cat(t, binding);
    if (dark) c.dark();
    await body(c);
  }, timeout: const Timeout(Duration(minutes: 3)));
}

/// 写真を送っている途中を見せる置き場所 (送る進み具合を、撮る側で決める)。
class CatalogUploadingStore extends LocalPhotoStore {
  CatalogUploadingStore(super.root);

  final progress = ValueNotifier<Map<String, PhotoUploadProgress>>(const {});
  final pending = ValueNotifier<Map<String, double?>>(const {});

  @override
  ValueListenable<Map<String, PhotoUploadProgress>> get uploads => progress;

  @override
  ValueListenable<Map<String, double?>> get pendingPhotos => pending;
}
