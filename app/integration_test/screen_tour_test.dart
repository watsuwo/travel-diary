// 主な画面を見本のデータで一通り開いて撮る (見た目の確認用)。地図は本物の Google マップを出す。
//
//   SHOT_DIR=build/tour flutter drive -d <デバイス ID> \
//     --driver=test_driver/integration_test.dart --target=integration_test/screen_tour_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odekake_techo/ui/app_mark.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/map_view.dart';

import '../test/support/fakes.dart';

final now = DateTime(2026, 11, 26, 10);

DateTime ago(int days) => now.subtract(Duration(days: days));

/// 空・海・日の簡単な絵を、写真の代わりに作る。
Future<void> paintPhoto(File file, int seed) async {
  final palettes = [
    [const Color(0xFF8EC5E8), const Color(0xFFF7E6D2), const Color(0xFF2F6F8F)],
    [const Color(0xFFF2B07A), const Color(0xFFF7D9B5), const Color(0xFF6B4E3D)],
    [const Color(0xFF3B3F6B), const Color(0xFFB5553E), const Color(0xFF1E2238)],
    [const Color(0xFFB9D8B0), const Color(0xFFEFF3E0), const Color(0xFF4E7A4A)],
    [const Color(0xFFE8C8D0), const Color(0xFFFBF8F1), const Color(0xFF8A6A5A)],
  ];
  final c = palettes[seed % palettes.length];
  const w = 900.0, h = 1200.0;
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
    Offset(200 + r.nextDouble() * 500, 300 + r.nextDouble() * 200),
    90,
    Paint()..color = const Color(0xFFFFF4D6).withValues(alpha: 0.9),
  );
  final ground = Path()..moveTo(0, h * 0.68);
  for (var x = 0.0; x <= w; x += 150) {
    ground.lineTo(x, h * (0.6 + r.nextDouble() * 0.12));
  }
  ground
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  canvas.drawPath(ground, Paint()..color = c[2]);
  final image = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await file.create(recursive: true);
  await file.writeAsBytes(bytes!.buffer.asUint8List());
}

AppData tourData() {
  Place place(
    String id,
    String name,
    PlaceTag tag,
    String by,
    int daysAgo,
    double lat,
    double lng, {
    String address = '',
  }) => Place(
    updatedAt: ago(daysAgo),
    id: id,
    name: name,
    tag: tag,
    addedBy: by,
    createdAt: ago(daysAgo),
    location: PlaceLocation(lat, lng),
    address: address,
  );

  return AppData(
    uid: 'me',
    pair: Pair(
      id: 'pair',
      members: ['me', 'you'],
      names: {'me': 'さき', 'you': 'けんた'},
      startedOn: DateTime(2025, 4, 12),
      inviteCode: 'ABC234',
    ),
    places: [
      place(
        'cafe',
        '海辺のカフェ',
        PlaceTag.food,
        'you',
        1,
        35.3072,
        139.5000,
        address: '神奈川県藤沢市',
      ),
      place('books', '谷中の古書店', PlaceTag.shop, 'you', 4, 35.7262, 139.7666),
      place('hakone', '箱根の温泉宿', PlaceTag.trip, 'me', 30, 35.2324, 139.1069),
      place(
        'kamakura',
        '鎌倉の大仏',
        PlaceTag.sightseeing,
        'me',
        60,
        35.3167,
        139.5358,
      ),
      place('curry', '下北沢のカレー', PlaceTag.food, 'you', 90, 35.6613, 139.6680),
      place(
        'aquarium',
        '江の島の水族館',
        PlaceTag.sightseeing,
        'me',
        80,
        35.3086,
        139.4807,
      ),
      place('takao', '高尾山', PlaceTag.nature, 'you', 400, 35.6251, 139.2436),
    ],
    plans: [
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'p1',
        title: '鎌倉の大仏',
        date: DateTime(2026, 12, 6),
        createdBy: 'me',
        placeIds: ['kamakura'],
      ),
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'p2',
        title: '箱根の温泉宿',
        date: DateTime(2026, 12, 19),
        createdBy: 'you',
        placeIds: ['hakone'],
      ),
    ],
    memories: [
      Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm1',
        title: '江の島の水族館',
        date: DateTime(2026, 11, 22),
        createdBy: 'you',
        placeIds: ['aquarium'],
        photos: ['photos/m1/1.png', 'photos/m1/2.png', 'photos/m1/3.png'],
      ),
      Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm2',
        title: '下北沢のカレー',
        date: DateTime(2026, 10, 3),
        createdBy: 'me',
        placeIds: ['curry'],
        photos: ['photos/m2/1.png', 'photos/m2/2.png'],
      ),
      Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm3',
        title: '花火大会',
        date: DateTime(2026, 8, 10),
        createdBy: 'me',
        photos: ['photos/m3/1.png'],
      ),
      Memory(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'm4',
        title: '紅葉の高尾山',
        date: DateTime(2025, 11, 26),
        createdBy: 'you',
        placeIds: ['takao'],
        photos: ['photos/m4/1.png', 'photos/m4/2.png'],
      ),
    ],
    specialDays: [
      SpecialDay(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'b1',
        kind: SpecialDayKind.birthday,
        title: 'けんた',
        date: DateTime(1998, 12, 14),
        createdBy: 'me',
      ),
    ],
  );
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // ずっと続くキャラクターの動きは、止まるのを待つ操作 (pumpAndSettle) を終わらせないので止める
  WalkingPair.idle = false;
  var n = 0;

  Future<void> settle(WidgetTester t, [int seconds = 0]) async {
    await t.pumpAndSettle();
    for (var i = 0; i < seconds * 4; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> shot(WidgetTester t, String name, {int wait = 0}) async {
    await settle(t, wait);
    n++;
    await binding.takeScreenshot('${n.toString().padLeft(2, '0')}_$name');
  }

  Future<void> tab(WidgetTester t, String label) async {
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await settle(t);
  }

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await settle(t);
  }

  testWidgets('はじめて開いたとき', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(), now: now)),
    );
    await shot(t, 'pairing');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await shot(t, 'pairing_scrolled');
  });

  testWidgets('ふたりそろったあと', (t) async {
    final root = Directory.systemTemp.createTempSync('tour');
    await t.runAsync(() async {
      var seed = 0;
      for (final m in tourData().memories) {
        for (final p in m.photos) {
          await paintPhoto(File('${root.path}/$p'), seed++);
        }
      }
    });
    final repo = MemoryAppRepository(tourData());
    final overrides = testOverrides(
      repo: repo,
      now: now,
      photoRoot: root,
      // 端末では本物の地図を出す
      mapView: Platform.isIOS || Platform.isAndroid
          ? (c) => GoogleMapView(config: c)
          : null,
    );
    await t.pumpWidget(testApp(overrides));
    await shot(t, 'home');
    await t.scrollUntilVisible(
      find.byKey(const Key('home.partnerNews')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await shot(t, 'home_scrolled');

    await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await settle(t);

    // 設定
    await t.tap(find.byIcon(Icons.settings_outlined));
    await shot(t, 'settings');
    for (final (key, name) in [
      ('settings.specialDays', 'special_days'),
      ('settings.notifications', 'notification_settings'),
      ('settings.account', 'account'),
      ('settings.unpair', 'unpair'),
    ]) {
      final f = find.byKey(Key(key));
      if (f.evaluate().isEmpty) continue;
      await t.ensureVisible(f);
      await settle(t);
      await t.tap(f);
      await shot(t, name);
      await back(t);
    }
    await back(t);

    // カレンダー
    await tab(t, 'カレンダー');
    await shot(t, 'calendar');
    await t.tap(find.byKey(const Key('calendar.day.11-29')));
    await shot(t, 'calendar_day');
    await t.tapAt(const Offset(10, 10));
    await settle(t);

    // 行きたい
    await tab(t, '行きたい');
    await shot(t, 'places');
    await t.tap(find.byKey(const Key('places.viewToggle')));
    await shot(t, 'places_map', wait: 4);
    await t.tap(find.byKey(const Key('places.viewToggle')));
    await settle(t);
    await t.tap(find.byKey(const Key('places.add')));
    await shot(t, 'save_place');
    await t.enterText(find.byKey(const Key('save.name')), '代々木公園');
    await shot(t, 'save_place_filled');
    // 「その他」からご飯に変えて保存する
    await t.tap(find.byKey(const Key('save.tag.food')));
    await t.pump();
    await t.tap(find.byKey(const Key('save.submit')));
    await settle(t);

    await t.tap(find.text('海辺のカフェ'));
    await shot(t, 'place_detail', wait: 3);
    await t.tap(find.byKey(const Key('place.schedule')));
    await shot(t, 'date_pick');
    // 日を押すと予定に入り、行きたいに戻る
    await t.tap(find.byKey(const Key('datePick.suggestion0')));
    await settle(t);
    await shot(t, 'after_schedule');

    // 思い出
    await tab(t, '思い出');
    await shot(t, 'memories_timeline');
    await t.tap(find.text('アルバム'));
    await shot(t, 'memories_album');
    await t.tap(find.text('地図'));
    await shot(t, 'memories_map', wait: 4);
    await t.tap(find.text('タイムライン'));
    await settle(t);
    await t.tap(find.text('江の島の水族館').first);
    await shot(t, 'memory_detail');
    await back(t);
    await t.tap(find.byKey(const Key('memories.add')));
    await shot(t, 'make_memory');
    await back(t);
  });

  testWidgets('ダークモード', (t) async {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    final root = Directory.systemTemp.createTempSync('tour-dark');
    await t.runAsync(() async {
      var seed = 0;
      for (final m in tourData().memories) {
        for (final p in m.photos) {
          await paintPhoto(File('${root.path}/$p'), seed++);
        }
      }
    });
    final repo = MemoryAppRepository(tourData());
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: repo,
          now: now,
          photoRoot: root,
          mapView: Platform.isIOS || Platform.isAndroid
              ? (c) => GoogleMapView(config: c)
              : null,
        ),
      ),
    );
    await shot(t, 'dark_home');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
    await shot(t, 'dark_home_scrolled');
    await tab(t, 'カレンダー');
    await t.tap(find.byKey(const Key('calendar.day.11-29')));
    await shot(t, 'dark_calendar');
    await tab(t, '行きたい');
    await shot(t, 'dark_places');
    await t.tap(find.text('海辺のカフェ'));
    await shot(t, 'dark_place_detail', wait: 3);
    await t.tap(find.byKey(const Key('place.schedule')));
    await shot(t, 'dark_date_pick');
    await back(t);
    await back(t);
    await t.tap(find.byKey(const Key('places.add')));
    await shot(t, 'dark_save_place');
    await back(t);
    await settle(t, 1);
    await tab(t, '思い出');
    await shot(t, 'dark_memories');
    await t.tap(find.text('アルバム'));
    await settle(t);
    await t.tap(find.byKey(const Key('memories.album.0')));
    await settle(t);
    await t.tap(find.byKey(const Key('photoViewer.memory')));
    await shot(t, 'dark_memory_photo');
    await t.tap(find.byKey(const Key('photoViewer.memory')));
    await shot(t, 'dark_memory_detail');
    await back(t);
    await tab(t, 'ホーム');
    await t.tap(find.byIcon(Icons.settings_outlined));
    await shot(t, 'dark_settings');
  });
}
