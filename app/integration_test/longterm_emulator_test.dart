// 長く使ったときの試験 (一時的なもの。コミットしない)。付き合って 3 年・毎週のようにおでかけしてきたふたりのデータを、
// エミュレーターに管理者として直接入れ (作った時刻を過去にするため)、そのふたりがしたくなりそうなことを画面で試す。
// かかった時間・例外・はみ出し・見え方を記録する。
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/firebase_setup.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/ids.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/questions.dart';
import 'package:odekake_techo/state/app_controller.dart'
    show photoStoreProvider;

import '../test/support/fakes.dart' show testOverrides, testApp;
import 'firebase_emulator_test.dart' show Device, clearEmulators, newPair;

const notesPath =
    '/private/tmp/claude-501/-Users-wataru-dev-travel-diary/42f77393-5a69-4404-acf1-0ed99d7b588d/scratchpad/longterm.txt';

void note(String s) {
  File(notesPath).writeAsStringSync('$s\n', mode: FileMode.append);
  // ignore: avoid_print
  print('[長期] $s');
}

final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==',
);

/// 型つきで Firestore の REST の値にする (DateTime は Timestamp)。
Map<String, Object?> encode(Object? v) => switch (v) {
  null => {'nullValue': null},
  final bool b => {'booleanValue': b},
  final int i => {'integerValue': '$i'},
  final double d => {'doubleValue': d},
  final String s => {'stringValue': s},
  final DateTime t => {'timestampValue': t.toUtc().toIso8601String()},
  final List<Object?> l => {
    'arrayValue': {'values': l.map(encode).toList()},
  },
  final Map<String, Object?> m => {
    'mapValue': {
      'fields': {for (final e in m.entries) e.key: encode(e.value)},
    },
  },
  _ => throw ArgumentError(v),
};

/// 管理者として、まとめて書く (ルールを通らない。作った時刻を過去にできる)。
Future<void> adminCommit(Map<String, Map<String, Object?>> docs) async {
  final client = HttpClient();
  const base = 'projects/$emulatorProjectId/databases/(default)/documents';
  try {
    final entries = docs.entries.toList();
    for (var i = 0; i < entries.length; i += 400) {
      final req = await client.postUrl(
        Uri.parse(
          'http://$emulatorHost:${EmulatorPorts.firestore}/v1/$base:commit',
        ),
      );
      req.headers
        ..set('Authorization', 'Bearer owner')
        ..contentType = ContentType.json;
      req.write(
        jsonEncode({
          'writes': [
            for (final e in entries.skip(i).take(400))
              {
                'update': {
                  'name': '$base/${e.key}',
                  'fields': {
                    for (final f in e.value.entries) f.key: encode(f.value),
                  },
                },
              },
          ],
        }),
      );
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) throw StateError(body);
    }
  } finally {
    client.close();
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('付き合って 3 年のふたり', (t) async {
    File(notesPath).writeAsStringSync('');
    var shots = 0;
    Future<void> shot(String name) async {
      try {
        await binding.takeScreenshot(
          'lt_${(shots++).toString().padLeft(2, '0')}_$name',
        );
      } catch (_) {}
    }

    final errors = <String, int>{};
    var where = 'データを入れる';
    final oldOnError = FlutterError.onError;
    FlutterError.onError = (d) {
      final k = '[$where] ${d.exceptionAsString().split('\n').first}';
      errors[k] = (errors[k] ?? 0) + 1;
      note('  ⚠ $k');
      // どのウィジェットがはみ出したかも残す
      final info = d
          .toString()
          .split('\n')
          .where((l) => l.contains('Column') || l.contains('creator'));
      for (final l in info.take(4)) {
        note('    $l');
      }
    };
    addTearDown(() => FlutterError.onError = oldOnError);

    Future<void> wait([int ms = 500]) async {
      for (var i = 0; i < ms ~/ 100; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    /// [f] が見えるまで待ち、かかった時間 (ms) を返す。見えなければ -1。
    Future<int> until(Finder f, {int seconds = 30}) async {
      final sw = Stopwatch()..start();
      while (sw.elapsed.inSeconds < seconds) {
        await t.pump(const Duration(milliseconds: 50));
        if (f.evaluate().isNotEmpty) return sw.elapsedMilliseconds;
      }
      return -1;
    }

    Future<void> tab(String label) async {
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await wait(900);
    }

    Future<void> step(String name, Future<void> Function() body) async {
      where = name;
      final sw = Stopwatch()..start();
      try {
        await body();
        note('○ $name (${sw.elapsedMilliseconds}ms)');
      } catch (e) {
        note('× $name: ${'$e'.split('\n').first}');
        await shot('fail');
        t.takeException();
        for (var i = 0; i < 3; i++) {
          final b = find.byType(BackButton).hitTestable();
          if (b.evaluate().isEmpty) break;
          await t.tap(b.last);
          await wait(600);
        }
      }
    }

    // ---- 3 年分のデータを入れる
    final seedWatch = Stopwatch()..start();
    await clearEmulators();
    final me = await Device.open('saki');
    final pair = newPair(me);
    await me.repo.createPair(pair);
    await me.until((d) => d.pair != null);
    final kenta = await Device.open('kenta');
    await kenta.repo.joinPair(code: pair.inviteCode, myName: 'けんた');
    await me.until((d) => d.pair?.isComplete ?? false);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final started = DateTime(today.year - 3, today.month, today.day);
    await me.repo.updatePair(startedOn: started);
    final p = 'pairs/${pair.id}';
    final rnd = Random(3);
    final uids = [me.uid, kenta.uid];
    const areas = [
      ('東京都', '渋谷区'),
      ('東京都', '台東区'),
      ('東京都', '世田谷区'),
      ('東京都', '港区'),
      ('神奈川県', '鎌倉市'),
      ('神奈川県', '横浜市'),
      ('神奈川県', '箱根町'),
      ('千葉県', '千葉市'),
      ('埼玉県', '川越市'),
      ('静岡県', '熱海市'),
      ('京都府', '京都市'),
      ('大阪府', '大阪市'),
      ('北海道', '札幌市'),
      ('沖縄県', '那覇市'),
    ];
    const kinds = [
      'カフェ',
      '食堂',
      '公園',
      '美術館',
      '温泉',
      '雑貨屋',
      'パン屋',
      '神社',
      '海',
      '展望台',
    ];
    final docs = <String, Map<String, Object?>>{};
    // 行きたい場所 320 件 (3 年かけて保存)。よく行く「海辺のカフェ」も入れる
    final placeIds = <String>[];
    for (var i = 0; i < 320; i++) {
      final id = i == 0 ? 'favorite-cafe' : newId();
      placeIds.add(id);
      final saved = started.add(
        Duration(days: (i * 3.4).floor(), hours: rnd.nextInt(12)),
      );
      final area = areas[rnd.nextInt(areas.length)];
      final located = rnd.nextDouble() < 0.7;
      docs['$p/places/$id'] = {
        'name': i == 0
            ? '海辺のカフェ'
            : '${area.$2}の${kinds[rnd.nextInt(kinds.length)]}${i ~/ 10}',
        'tag': PlaceTag.values[rnd.nextInt(PlaceTag.values.length)].name,
        'addedBy': uids[i % 2],
        'createdAt': saved,
        'updatedAt': saved,
        'url': '',
        'address': '',
        'lat': located ? 35.0 + rnd.nextDouble() : null,
        'lng': located ? 139.0 + rnd.nextDouble() : null,
        'area': located ? {'prefecture': area.$1, 'city': area.$2} : null,
      };
    }
    // 予定 260 件 (過去 3 年、ほぼ毎週末) と、これからの予定 6 件。思い出 200 件 (80 件に写真)
    final photoUploads = <String>[];
    var memoryCount = 0;
    for (var i = 0; i < 266; i++) {
      final future = i >= 260;
      final date = future
          ? today.add(Duration(days: 3 + (i - 260) * 7))
          : started.add(Duration(days: 7 + (i * 4.15).floor()));
      if (!future && !date.isBefore(today)) continue;
      final placeId = i % 13 == 0 ? 'favorite-cafe' : placeIds[(i * 7) % 320];
      final id = newId();
      final created = date.subtract(const Duration(days: 5));
      docs['$p/plans/$id'] = {
        'title': i % 13 == 0 ? '海辺のカフェでランチ' : 'おでかけ $i',
        'date': ymd(date),
        'createdBy': uids[i % 2],
        'createdAt': created,
        'updatedAt': created,
        'placeIds': [placeId],
        'address': '',
        if (i % 3 == 0) 'startTime': '1${i % 10}:00',
      };
      if (!future && memoryCount < 200 && i % 4 != 3) {
        memoryCount++;
        final mid = newId();
        final photos = <String>[
          if (memoryCount % 5 < 2)
            for (var k = 0; k < 1 + rnd.nextInt(3); k++)
              storagePhotoPath(
                pairId: pair.id,
                memoryId: mid,
                index: k,
                source: 'a.png',
              ),
        ];
        photoUploads.addAll(photos);
        final made = date.add(const Duration(days: 1));
        docs['$p/memories/$mid'] = {
          'title': i % 13 == 0
              ? '海辺のカフェ ${date.year}'
              : '思い出 ${date.year}-${date.month}-${date.day}',
          'date': ymd(date),
          'createdBy': uids[(i + 1) % 2],
          'createdAt': made,
          'updatedAt': made,
          'planId': id,
          'placeIds': [placeId],
          'photos': photos,
        };
      }
    }
    // ちょうど 1 年前の今日の思い出
    final oneYearAgo = DateTime(today.year - 1, today.month, today.day);
    docs['$p/memories/one-year-ago'] = {
      'title': '1年前の水族館',
      'date': ymd(oneYearAgo),
      'createdBy': me.uid,
      'createdAt': oneYearAgo,
      'updatedAt': oneYearAgo,
      'planId': null,
      'placeIds': <Object?>[],
      'photos': <Object?>[],
    };
    // 記念日と誕生日
    for (final (id, kind, title, date, by) in [
      (
        'bd-me',
        'birthday',
        'さき',
        DateTime(1998, today.month, (today.day % 27) + 1),
        me.uid,
      ),
      ('bd-kenta', 'birthday', 'けんた', DateTime(1996, 3, 14), kenta.uid),
      ('first-met', 'other', '初めて会った日', DateTime(started.year, 1, 20), me.uid),
      (
        'engaged',
        'other',
        'プロポーズの日',
        DateTime(today.year - 1, 7, 7),
        kenta.uid,
      ),
    ]) {
      docs['$p/specialDays/$id'] = {
        'kind': kind,
        'title': title,
        'date': ymd(date),
        'createdBy': by,
        'createdAt': started,
        'updatedAt': started,
        'yearly': true,
      };
    }
    // 答え合わせの質問: 38 問すべて、ふたりとも答え終えている
    for (final (i, q) in questions.indexed) {
      final on = started.add(Duration(days: 30 + i * 9));
      docs['$p/questions/${q.id}'] = {
        'answeredOn': {me.uid: ymd(on), kenta.uid: ymd(on)},
      };
      for (final u in uids) {
        docs['$p/answers/${answerDocId(q.id, u)}'] = {
          'questionId': q.id,
          'uid': u,
          'text': u == me.uid ? 'さきの答え $i' : 'けんたの答え $i',
          'answeredAt': on.toIso8601String(),
        };
      }
    }
    note('入れる: 文書${docs.length} 写真${photoUploads.length}');
    await adminCommit(docs);
    note('文書を入れた (${seedWatch.elapsedMilliseconds}ms)');
    for (var i = 0; i < photoUploads.length; i += 20) {
      await Future.wait([
        for (final path in photoUploads.skip(i).take(20))
          me.storage.ref(path).putData(png),
      ]);
    }
    note('写真を上げた (${seedWatch.elapsedMilliseconds}ms)');
    final memoriesExpected = docs.keys
        .where((k) => k.contains('/memories/'))
        .length;
    await me.until(
      (d) => d.memories.length == memoriesExpected && d.places.length == 320,
    );
    note(
      'データ: 場所${me.now.places.length} 予定${me.now.plans.length} 思い出${me.now.memories.length} 写真${photoUploads.length} 質問${me.now.questionProgress.length} 記念日${me.now.specialDays.length} (入れるのに ${seedWatch.elapsedMilliseconds}ms)',
    );

    // ---- アプリを開く
    final tmp = Directory.systemTemp.createTempSync('longterm');
    final photoRoot = Directory('${tmp.path}/docs')..createSync();
    final shared = <List<String>>[];
    final pick = (File('${tmp.path}/new.png')..writeAsBytesSync(png)).path;
    final overrides = testOverrides(
      repo: me.repo,
      clock: DateTime.now,
      photoRoot: photoRoot,
      pickedPhotos: [pick],
      shared: shared,
      exportRoot: Directory('${tmp.path}/export')..createSync(),
    );
    overrides[1] = photoStoreProvider.overrideWithValue(
      FirebasePhotoStore(photoRoot, me.storage),
    );
    final launch = Stopwatch()..start();
    await t.pumpWidget(testApp(overrides));
    final homeMs = await until(find.byType(NavigationBar));
    note('起動からホームが出るまで: ${homeMs}ms (計 ${launch.elapsedMilliseconds}ms)');
    await wait(1500);
    await shot('home');

    await step('ホームを下まで見る (1年前の今日・記念日・今日の質問)', () async {
      note(
        '  今日の質問のカード=${find.text('今日の質問').evaluate().isNotEmpty} '
        '答え合わせのカード=${find.text('今日の答え合わせ').evaluate().isNotEmpty}',
      );
      note(
        '  1年前の今日=${find.textContaining('1年前の今日').evaluate().isNotEmpty || find.text('1年前の水族館').evaluate().isNotEmpty}',
      );
      for (var i = 0; i < 4; i++) {
        await t.fling(
          find.byType(Scrollable).first,
          const Offset(0, -600),
          2000,
        );
        await wait(700);
        await shot('home_scroll_$i');
      }
      note(
        '  3周年の表示=${find.textContaining('3周年').evaluate().isNotEmpty} 「これまでの質問」=${find.textContaining('これまでの質問').evaluate().isNotEmpty}',
      );
    });

    await step('これまでの質問 (38 問) を見る', () async {
      final f = find.textContaining('これまでの質問');
      if (f.evaluate().isEmpty) {
        await tab('設定');
        await t
            .scrollUntilVisible(
              f,
              200,
              scrollable: find.byType(Scrollable).first,
            )
            .catchError((_) {});
      }
      await t.tap(f.first);
      final ms = await until(find.textContaining('さきの答え'));
      await wait(800);
      await shot('question_history');
      await t.fling(find.byType(Scrollable).last, const Offset(0, -3000), 3000);
      await wait(800);
      await shot('question_history_end');
      note('  開くまで ${ms}ms');
      await t.tap(find.byType(BackButton).last);
      await wait();
    });

    await step('行きたい: 320 件を下までスクロールする', () async {
      await tab('行きたい');
      await shot('places');
      final sw = Stopwatch()..start();
      for (var i = 0; i < 15; i++) {
        await t.fling(
          find.byType(Scrollable).last,
          const Offset(0, -2500),
          4000,
        );
        await wait(300);
      }
      note(
        '  下まで ${sw.elapsedMilliseconds}ms 行っていない/行ったの数: '
        '${find.textContaining('行っていない(').evaluate().map((e) => (e.widget as Text).data)} '
        '${find.textContaining('行った(').evaluate().map((e) => (e.widget as Text).data)}',
      );
      await shot('places_bottom');
    });

    await step('行った場所を見て、よく行く「海辺のカフェ」を探して開く', () async {
      await t.tap(find.textContaining('行った(').first);
      await wait(800);
      await shot('places_visited');
      // 海辺のカフェはこれからの予定もあるので「行っていない」の方にある
      await t.tap(find.textContaining('行っていない(').first);
      await wait(800);
      await t.enterText(find.byType(TextField).first, '海辺');
      await wait(800);
      await t.tap(find.text('海辺のカフェ').first);
      await wait(1500);
      await shot('favorite_detail');
      for (var i = 0; i < 3; i++) {
        await t.fling(
          find.byType(Scrollable).last,
          const Offset(0, -1500),
          3000,
        );
        await wait(500);
      }
      await shot('favorite_detail_bottom');
      note(
        '  何回行ったかの表示=${find.textContaining('回行った').evaluate().map((e) => (e.widget as Text).data).toList()}',
      );
      await t.tap(find.byType(BackButton).last);
      await wait();
      await t.tap(find.text('条件を外す').first);
      await wait();
    });

    await step('行きたい: 地域のシート (14 の市区町村)', () async {
      await t.ensureVisible(find.byKey(const Key('places.areas')));
      await t.tap(find.byKey(const Key('places.areas')));
      await wait(800);
      await shot('areas_sheet');
      await t.fling(find.byType(Scrollable).last, const Offset(0, -1500), 3000);
      await wait(600);
      await shot('areas_sheet_bottom');
      await t.tapAt(const Offset(20, 80));
      await wait(800);
    });

    await step('カレンダーを 3 年前までさかのぼる', () async {
      await tab('カレンダー');
      final sw = Stopwatch()..start();
      for (var i = 0; i < 36; i++) {
        await t.tap(find.byTooltip('前の月').first).catchError((_) async {
          await t.tap(find.byIcon(Icons.chevron_left).first);
        });
        await t.pump(const Duration(milliseconds: 150));
      }
      await wait(800);
      note('  36 か月さかのぼるのに ${sw.elapsedMilliseconds}ms');
      await shot('calendar_3years_ago');
      await t.fling(find.byType(Scrollable).first, const Offset(0, -800), 2000);
      await wait(600);
      await shot('calendar_3years_ago_list');
    });

    await step('思い出: 年の札とアルバムと地図', () async {
      await tab('思い出');
      await shot('memories');
      final sw = Stopwatch()..start();
      for (var i = 0; i < 10; i++) {
        await t.fling(
          find.byType(Scrollable).last,
          const Offset(0, -3000),
          4000,
        );
        await wait(250);
      }
      note('  タイムラインを下まで ${sw.elapsedMilliseconds}ms');
      await shot('memories_timeline_bottom');
      await t.tap(find.text('アルバム'));
      await wait(1500);
      await shot('album');
      await t.tap(find.text('地図'));
      await wait(1500);
      await shot('memories_map');
      await t.tap(find.text('タイムライン'));
      await wait(800);
      final yearChip = find.text('${started.year}年');
      await t.ensureVisible(yearChip);
      await t.tap(yearChip);
      await wait(800);
      await shot('memories_first_year');
    });

    await step('思い出: 場所の名前で何年分も探す', () async {
      await t.enterText(find.byType(TextField).first, '海辺のカフェ');
      await wait(1000);
      await shot('memories_search_cafe');
      note(
        '  「海辺のカフェ」の思い出: ${find.textContaining('海辺のカフェ ').evaluate().length} 件見えている',
      );
      await t.tap(find.text('条件を外す').first);
      await wait();
    });

    await step('3 年前の思い出を開いて写真を足す', () async {
      await t.ensureVisible(find.text('${started.year}年'));
      await t.tap(find.text('${started.year}年'));
      await wait(800);
      await t.tap(find.byType(Card).hitTestable().first);
      await wait(1200);
      await shot('old_memory');
      await t.tap(find.byTooltip('編集'));
      await wait(1000);
      final add = find.byKey(const Key('memory.addPhotos'));
      await t.ensureVisible(add);
      await wait(400);
      await t.tap(add);
      await wait(800);
      final sw = Stopwatch()..start();
      await t.tap(find.widgetWithText(FilledButton, '保存').hitTestable().last);
      final ms = await until(
        find.byType(FilledButton).hitTestable().evaluate().isEmpty
            ? find.byType(BackButton)
            : find.byType(BackButton),
      );
      await wait(2500);
      note('  写真を足して保存 ${sw.elapsedMilliseconds}ms ($ms)');
      await shot('old_memory_after');
      await t.tap(find.byType(BackButton).last);
      await wait();
    });

    note(
      '拒まれた書き込み: ${me.writeErrors.map((e) => '$e'.split('\n').first).toSet()}',
    );
    note('画面の例外・はみ出し: $errors');
    FlutterError.onError = oldOnError;
    await kenta.close();
    await me.close();
  }, timeout: const Timeout(Duration(minutes: 25)));
}
