// 思い出のタブのアルバムと地図 (docs/DESIGN.md の「09 思い出: タイムライン・アルバム・思い出マップ」)。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/ui/app_mark.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/photo_library.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/memory_views.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/memory_detail_screen.dart';
import 'package:odekake_techo/ui/photo_upload_progress.dart';
import 'package:odekake_techo/ui/photo_viewer_screen.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Place place(String id, String name, {PlaceLocation? location}) => Place(
  updatedAt: DateTime(2024, 1, 1),
  id: id,
  name: name,
  addedBy: 'me',
  createdAt: DateTime(2024, 1, 1),
  location: location,
);

Memory memory(
  String id,
  String title,
  DateTime date, {
  List<String> placeIds = const [],
  List<String> photos = const [],
}) => Memory(
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  id: id,
  title: title,
  date: date,
  createdBy: 'me',
  placeIds: placeIds,
  photos: photos,
);

final places = [
  place('cafe', '海辺のカフェ', location: const PlaceLocation(35.30, 139.55)),
  place('aquarium', '水族館', location: const PlaceLocation(35.62, 139.78)),
  place('park', '公園'), // 位置がない
];

final memories = [
  memory(
    'm1',
    '初めてのカフェ',
    DateTime(2024, 4, 6),
    placeIds: ['cafe'],
    photos: ['a1.jpg', 'a2.jpg'],
  ),
  memory(
    'm2',
    'また海辺のカフェ',
    DateTime(2024, 5, 4),
    placeIds: ['cafe'],
    photos: ['b1.jpg'],
  ),
  memory('m3', 'ペンギン', DateTime(2024, 4, 20), placeIds: ['aquarium']),
  memory('m4', 'お花見', DateTime(2024, 3, 30), placeIds: ['park']),
  memory('m5', '家でごはん', DateTime(2024, 3, 1)),
];

void main() {
  Future<void> open(
    WidgetTester t, {
    List<Memory>? list,
    FakePhotoLibrary? library,
    MemoryAppRepository? repo,
    Directory? photoRoot,
    List<String> pickedPhotos = const [],
    List<List<String>>? shared,
    List<int?>? pickLimits,
    PhotoStore? photoStore,
  }) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      testApp(
        testOverrides(
          photoLibrary: library,
          photoRoot: photoRoot,
          pickedPhotos: pickedPhotos,
          shared: shared,
          pickLimits: pickLimits,
          photoStore: photoStore,
          repo:
              repo ??
              MemoryAppRepository(
                seededData(withPartner: true)
                    .copyWith(places: places, memories: list ?? memories),
              ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, '思い出');
  }

  Future<void> show(WidgetTester t, String view) async {
    await t.tap(
      find.descendant(
        of: find.byKey(const Key('memories.view')),
        matching: find.text(view),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('はじめはタイムライン。アルバムでは写真を新しい思い出から並べ、押した写真を大きく表示し、その思い出を開ける', (
    t,
  ) async {
    await open(t);
    expect(find.text('また海辺のカフェ'), findsOneWidget);
    await show(t, 'アルバム');
    // 5/4 の 1 枚 → 4/6 の 2 枚。写真のない思い出は出さない
    expect(find.byKey(const Key('memories.album.2')), findsOneWidget);
    expect(find.byKey(const Key('memories.album.3')), findsNothing);
    await t.tap(find.byKey(const Key('memories.album.2')));
    await t.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        t.element(find.byKey(const Key('photoViewer.counter'))),
      ).style.color,
      Colors.white,
    );
    await t.tap(find.byKey(const Key('photoViewer.memory')));
    await t.pumpAndSettle();
    expect(find.byType(MemoryDetailScreen), findsOneWidget);
    expect(find.text('初めてのカフェ'), findsWidgets);
  });

  testWidgets('アルバムの写真は、思い出の題と日付を読み上げる', (t) async {
    final handle = t.ensureSemantics();
    await open(t);
    await show(t, 'アルバム');
    expect(
      t.getSemantics(find.byKey(const Key('memories.album.0'))),
      isSemantics(label: 'また海辺のカフェ・5月4日(土)', isButton: true),
    );
    expect(
      t.getSemantics(find.byKey(const Key('memories.album.2'))).label,
      contains('写真(2枚中2枚目)'),
    );
    handle.dispose();
  });

  testWidgets('写真のある思い出がなければ、アルバムでそう書く', (t) async {
    await open(t, list: [memories[2]]);
    await show(t, 'アルバム');
    expect(find.text('写真のある思い出はまだありません。'), findsOneWidget);
  });

  testWidgets('年を広げても検索語が残り、写真や場所のない結果を一覧で開ける', (t) async {
    await open(
      t,
      list: [
        memory('new', '遠足', DateTime(2025)),
        memory('old', '海辺の散歩', DateTime(2024)),
      ],
    );
    await t.tap(find.byKey(const Key('memories.years')));
    await t.pumpAndSettle();
    await t.tap(find.text('2025年'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('list.search')), '海辺');
    await t.pump();
    await t.tap(find.text('すべての年で検索'));
    await t.pumpAndSettle();
    expect(find.text('海辺の散歩'), findsOneWidget);
    await show(t, 'アルバム');
    expect(find.text('条件に合う思い出に写真がありません。'), findsOneWidget);
    await show(t, '地図');
    expect(find.text('地図に表示できる場所がありません。'), findsOneWidget);
    await t.tap(find.text('タイムラインで見る'));
    await t.pumpAndSettle();
    expect(find.text('海辺の散歩'), findsOneWidget);
    expect(find.text('遠足'), findsNothing);
  });

  testWidgets('地図では同じ場所の思い出を 1 本にまとめ、位置のない思い出の数を出す', (t) async {
    await open(t);
    await show(t, '地図');
    expect(find.text('pin:海辺のカフェ(2件)'), findsOneWidget);
    expect(find.text('pin:水族館'), findsOneWidget);
    expect(
      find.text('地図に表示できない思い出が2件あります。思い出を編集して行った場所を選ぶと、地図に出ます。'),
      findsOneWidget,
    );

    // 1 つならその思い出を開く
    await t.tap(find.byKey(const Key('map.pin.aquarium')));
    await t.pumpAndSettle();
    expect(find.byType(MemoryDetailScreen), findsOneWidget);
    Navigator.of(t.element(find.byType(MemoryDetailScreen))).pop();
    await t.pumpAndSettle();

    // 2 つ以上なら、その場所の思い出を新しい順に出す
    await t.tap(find.byKey(const Key('map.pin.cafe')));
    await t.pumpAndSettle();
    expect(find.text('海辺のカフェの思い出'), findsOneWidget);
    final first = t.getTopLeft(find.byKey(const Key('memories.atPlace.m2')));
    final second = t.getTopLeft(find.byKey(const Key('memories.atPlace.m1')));
    expect(first.dy, lessThan(second.dy));
    await t.tap(find.byKey(const Key('memories.atPlace.m1')));
    await t.pumpAndSettle();
    expect(find.byType(MemoryDetailScreen), findsOneWidget);
  });

  test('アルバムの写真の順と、地図のまとめ方', () {
    expect(
      [for (final p in albumPhotos(memories)) p.path],
      ['b1.jpg', 'a1.jpg', 'a2.jpg'],
    );
    final (:pins, :unplaced) = memoryPins(memories, places);
    expect(
      {
        for (final p in pins) p.id: [for (final m in p.memories) m.id],
      },
      {
        'cafe': ['m2', 'm1'],
        'aquarium': ['m3'],
      },
    );
    // 位置のない場所 (公園) と、場所のない思い出
    expect(unplaced, 2);
    // 消えた場所の思い出も、置けない数に入る
    expect(
      memoryPins([
        memory('x', 'x', DateTime(2024), placeIds: ['gone']),
      ], places).unplaced,
      1,
    );
  });

  test('同じ日の思い出は、作った時刻の新しい順に並べる', () {
    Memory at(String id, DateTime date, DateTime createdAt) => Memory(
      createdAt: createdAt,
      updatedAt: createdAt,
      id: id,
      title: id,
      date: date,
      createdBy: 'me',
    );
    final sorted = newestFirst([
      at('old-same-day', DateTime(2024, 5, 4), DateTime(2024, 5, 4, 9)),
      at('newer-day', DateTime(2024, 5, 5), DateTime(2024, 5, 5, 8)),
      at('new-same-day', DateTime(2024, 5, 4), DateTime(2024, 5, 4, 21)),
      at('mid-same-day', DateTime(2024, 5, 4), DateTime(2024, 5, 4, 15)),
    ]);
    expect(sorted.map((m) => m.id), [
      'newer-day',
      'new-same-day',
      'mid-same-day',
      'old-same-day',
    ]);
  });

  testWidgets('思い出の詳細で、写真が一覧で見え、押すと大きく見られる。めくると何枚目かが変わる', (t) async {
    await open(t);
    // アルバムの 3 枚目 (初めてのカフェの 2 枚目) から開く
    await show(t, 'アルバム');
    await t.tap(find.byKey(const Key('memories.album.2')));
    await t.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await t.tap(find.byKey(const Key('photoViewer.memory')));
    await t.pumpAndSettle();
    expect(find.byType(MemoryDetailScreen), findsOneWidget);
    // 詳細の上端には写真、題名は写真の下。ヘッダーにはカメラのふたり。
    // 通し番号と、だれが残したかは出さない (ふたりのものなので。2026-12-11)
    expect(find.textContaining('No.'), findsNothing);
    expect(find.textContaining('が残した思い出'), findsNothing);
    expect(
      t.widget<WalkingPair>(find.byType(WalkingPair)).pose,
      PairPose.camera,
    );
    expect(
      t.getBottomLeft(find.byKey(const Key('memory.photo.0'))).dy,
      lessThan(t.getTopLeft(find.text('初めてのカフェ')).dy),
    );
    // 2 枚目からは、題名と行った場所の下に、枚数の見出しと縦の一覧で出る
    expect(find.text('写真2枚'), findsOneWidget);
    expect(
      t.getTopLeft(find.byKey(const Key('memory.photo.1'))).dy,
      greaterThan(t.getBottomLeft(find.text('海辺のカフェ').last).dy),
    );
    expect(find.byKey(const Key('memory.photo.0')), findsOneWidget);
    expect(find.byKey(const Key('memory.photo.1')), findsOneWidget);
    expect(find.bySemanticsLabel('写真(2枚中1枚目)'), findsOneWidget);
    // 行った場所と、そこへのリンク
    expect(find.text('行った場所'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('memory.place.cafe')),
        matching: find.text('海辺のカフェ'),
      ),
      findsOneWidget,
    );

    // 2 枚目を押すと、大きく見られる。めくると 1 枚目になる
    await t.tap(find.byKey(const Key('memory.photo.1')));
    await t.pumpAndSettle();
    expect(find.byType(PhotoViewerScreen), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
    await t.drag(
      find.byKey(const Key('photoViewer.pages')),
      const Offset(400, 0),
    );
    await t.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('大きく見る画面から、写真を端末に保存できる。許可がなければ、設定を案内する', (t) async {
    final library = FakePhotoLibrary();
    await open(t, library: library);
    await show(t, 'アルバム');
    await t.tap(find.byKey(const Key('memories.album.1')));
    await t.pumpAndSettle();

    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('photoViewer.save')));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(library.saved, hasLength(1));
    // 写真のアプリでは思い出の日の写真として並ぶので、どの日として保存したかを伝える
    expect(find.textContaining('の写真として、端末に保存しました'), findsOneWidget);

    library.saveResult = PhotoSaveResult.denied;
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('photoViewer.save')));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.textContaining('写真への追加を許可'), findsOneWidget);
    // 知らせが閉じるまで進める (開いたまま終わると、あとからタイマーが落ちる)
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
  });

  testWidgets('大きく見る画面のごみ箱で、見ている 1 枚だけを消せる。最後の 1 枚を消すと閉じる', (t) async {
    final root = Directory.systemTemp.createTempSync('photos');
    addTearDown(() => root.deleteSync(recursive: true));
    final repo = MemoryAppRepository(
      seededData(withPartner: true)
          .copyWith(places: places, memories: memories),
    );
    await open(t, repo: repo, photoRoot: root);
    // アルバムの 3 枚目 (初めてのカフェの 2 枚目) から開く
    await show(t, 'アルバム');
    await t.tap(find.byKey(const Key('memories.album.2')));
    await t.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);

    // やめると消えない
    await t.tap(find.byKey(const Key('photoViewer.delete')));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await t.tap(find.text('やめる'));
    await t.pumpAndSettle();
    expect(repo.data!.memories.firstWhere((m) => m.id == 'm1').photos, [
      'a1.jpg',
      'a2.jpg',
    ]);

    // 2 枚目を消すと、1 枚目が残り「1 / 1」になる。題名と場所は変わらない
    await t.tap(find.byKey(const Key('photoViewer.delete')));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(find.widgetWithText(OutlinedButton, '削除'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    var m = repo.data!.memories.firstWhere((m) => m.id == 'm1');
    expect(m.photos, ['a1.jpg']);
    expect(m.title, '初めてのカフェ');
    expect(m.placeIds, ['cafe']);
    expect(find.text('1 / 1'), findsOneWidget);

    // 最後の 1 枚を消すと、大きく見る画面を閉じる
    await t.tap(find.byKey(const Key('photoViewer.delete')));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(find.widgetWithText(OutlinedButton, '削除'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    m = repo.data!.memories.firstWhere((m) => m.id == 'm1');
    expect(m.photos, isEmpty);
    expect(find.byType(PhotoViewerScreen), findsNothing);
  });

  testWidgets('タイムラインは題名を日付の右に置き、行った場所は名前を「、」でつないで全部出す', (t) async {
    await open(
      t,
      list: [
        memory(
          'multi',
          '海の日',
          DateTime(2024, 7, 15),
          placeIds: ['cafe', 'aquarium', 'park'],
        ),
      ],
    );
    expect(find.text('海辺のカフェ、水族館、公園'), findsOneWidget);
    expect(find.textContaining('ほか'), findsNothing);
    // 題名は日付と同じ行
    expect(
      (t.getCenter(find.text('海の日')).dy - t.getCenter(find.text('7.15')).dy)
          .abs(),
      lessThan(8),
    );
    expect(
      t.getTopLeft(find.text('海の日')).dx,
      greaterThan(t.getTopRight(find.text('7.15')).dx),
    );
  });

  testWidgets('写真が 1 枚なら、一覧にも 1 枚だけ出る', (t) async {
    await open(t);
    await t.tap(find.text('また海辺のカフェ'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('memory.photo.0')), findsOneWidget);
    expect(find.byKey(const Key('memory.photo.1')), findsNothing);
  });

  testWidgets('タイムラインの行は、左に日付を出す。写真のある思い出だけ、右に最初の写真のサムネを出す', (t) async {
    await open(t);
    expect(find.byKey(const Key('memories.thumb.m2')), findsOneWidget);
    // 写真のない思い出には、色の付いた面の代わりの絵を出さない
    expect(find.byKey(const Key('memories.thumb.m3')), findsNothing);
    await t.scrollUntilVisible(
      find.text('家でごはん'),
      200,
      // 思い出の一覧 (検索欄の中の Scrollable ではなく)
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.byKey(const Key('memories.thumb.m5')), findsNothing);
    // 場所も写真もない思い出も、日付は左に出る
    expect(find.text('3.1'), findsOneWidget);
  });

  testWidgets('一覧の「写真を足す」で、編集を開かずに写真を足せる。ほかの項目は変わらない', (t) async {
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
    );
    final dir = Directory.systemTemp.createTempSync('picked');
    addTearDown(() => dir.deleteSync(recursive: true));
    final picked = File('${dir.path}/new.png')..writeAsBytesSync(png);
    final root = Directory.systemTemp.createTempSync('photos');
    addTearDown(() => root.deleteSync(recursive: true));
    final repo = MemoryAppRepository(
      seededData(withPartner: true)
          .copyWith(places: places, memories: memories),
    );
    await open(t, repo: repo, photoRoot: root, pickedPhotos: [picked.path]);
    await t.tap(find.byKey(const Key('memories.addPhoto.m3')));
    for (var i = 0; i < 100; i++) {
      if (repo.data!.memories.any((m) => m.id == 'm3' && m.photos.isNotEmpty)) {
        break;
      }
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pump();
    }
    await t.pumpAndSettle();

    final m = repo.data!.memories.firstWhere((m) => m.id == 'm3');
    expect(m.photos, hasLength(1));
    expect(m.title, 'ペンギン');
    expect(m.placeIds, ['aquarium']);
  });

  testWidgets('詳細の「写真を足す」で、編集を開かずに写真を足せる。ほかの項目は変わらない', (t) async {
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
    );
    final dir = Directory.systemTemp.createTempSync('picked');
    addTearDown(() => dir.deleteSync(recursive: true));
    final picked = File('${dir.path}/new.png')..writeAsBytesSync(png);
    final root = Directory.systemTemp.createTempSync('photos');
    addTearDown(() => root.deleteSync(recursive: true));
    final repo = MemoryAppRepository(
      seededData(withPartner: true)
          .copyWith(places: places, memories: memories),
    );
    await open(t, repo: repo, photoRoot: root, pickedPhotos: [picked.path]);
    await t.ensureVisible(find.text('ペンギン'));
    await t.tap(find.text('ペンギン'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('memory.photos')), findsNothing);
    // 写真がなくても、写真が入る場所に押せる枠を置く (下のボタンとは重ねない)
    expect(find.byKey(const Key('memory.addPhoto')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('memory.addPhoto')),
        matching: find.text('写真を足す'),
      ),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('memory.addPhoto')));
    for (var i = 0; i < 100; i++) {
      if (repo.data!.memories.any((m) => m.id == 'm3' && m.photos.isNotEmpty)) {
        break;
      }
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pump();
    }
    await t.pumpAndSettle();

    final m = repo.data!.memories.firstWhere((m) => m.id == 'm3');
    expect(m.photos, hasLength(1));
    expect(m.title, 'ペンギン');
    expect(m.placeIds, ['aquarium']);
  });

  group('写真は 1 つの思い出に 500 枚まで (ルールで断られて、足した写真が消えないように)', () {
    Future<MemoryAppRepository> openPenguin(
      WidgetTester t, {
      required int photos,
      required int picking,
      required List<int?> limits,
    }) async {
      final dir = Directory.systemTemp.createTempSync('picked');
      addTearDown(() => dir.deleteSync(recursive: true));
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
      );
      final picked = [
        for (var i = 0; i < picking; i++)
          (File('${dir.path}/new$i.png')..writeAsBytesSync(png)).path,
      ];
      final root = Directory.systemTemp.createTempSync('photos');
      addTearDown(() => root.deleteSync(recursive: true));
      final repo = MemoryAppRepository(
        seededData(withPartner: true).copyWith(
          places: places,
          memories: [
            memory(
              'm3',
              'ペンギン',
              DateTime(2024, 4, 20),
              photos: [for (var i = 0; i < photos; i++) 'old$i.jpg'],
            ),
          ],
        ),
      );
      await open(
        t,
        repo: repo,
        photoRoot: root,
        pickedPhotos: picked,
        pickLimits: limits,
      );
      await t.tap(find.text('ペンギン'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.addPhoto')));
      return repo;
    }

    int photosOf(MemoryAppRepository repo) =>
        repo.data!.memories.single.photos.length;

    testWidgets('残りの枚数までしか選ばせず、選ぶ画面が守らなくても残りまでにして知らせる', (t) async {
      final limits = <int?>[];
      final repo = await openPenguin(
        t,
        photos: 498,
        picking: 5,
        limits: limits,
      );
      for (var i = 0; i < 100 && photosOf(repo) == 498; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await t.pump();
      }
      await t.pump();
      expect(limits, [2]);
      expect(photosOf(repo), maxMemoryPhotos);
      expect(find.text('写真は1つの思い出に500枚までです。2枚を追加しました。'), findsOneWidget);
    });

    testWidgets('500 枚あれば、選ぶ画面を開かずに知らせる', (t) async {
      final limits = <int?>[];
      final repo = await openPenguin(
        t,
        photos: 500,
        picking: 1,
        limits: limits,
      );
      await t.pump();
      expect(limits, isEmpty);
      expect(photosOf(repo), 500);
      expect(find.text('写真は1つの思い出に500枚までです。'), findsOneWidget);
    });
  });

  testWidgets('写真を送っているあいだは、詳細とタイムラインに進み具合を出す。送り終わったら消す', (t) async {
    final root = Directory.systemTemp.createTempSync('photos');
    addTearDown(() => root.deleteSync(recursive: true));
    final store = _UploadingStore(root);
    await open(t, photoStore: store);
    store.progress.value = {'m3': const PhotoUploadProgress(done: 2, total: 5)};
    await t.pump();
    await t.ensureVisible(find.text('ペンギン'));
    expect(
      find.descendant(
        of: find.byKey(const Key('memories.ticket.m3')),
        matching: find.text('写真を送っています 2 / 5'),
      ),
      findsOneWidget,
    );
    // ほかの思い出には出さない
    expect(find.byKey(const Key('photoUpload.m1')), findsNothing);

    await t.tap(find.text('ペンギン'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('photoUpload.m3')), findsOneWidget);
    expect(
      t
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.4,
    );

    store.progress.value = {
      'm3': const PhotoUploadProgress(done: 2, total: 5, stalled: true),
    };
    await t.pump();
    expect(
      find.text('インターネットにつながっていないため、3枚の写真をまだ送れていません。つながったら、自動で送ります。'),
      findsOneWidget,
    );

    store.progress.value = const {};
    await t.pumpAndSettle();
    expect(find.byKey(const Key('photoUpload.m3')), findsNothing);
    expect(find.byKey(const Key('photoUpload.m3.stalled')), findsNothing);
  });

  testWidgets(
    '詳細では、送っている進み具合を下に固定したバーに出す。届いていない写真には印を付け、送り終わったら「送りました」を 3 秒出す',
    (t) async {
      final root = Directory.systemTemp.createTempSync('photos');
      addTearDown(() => root.deleteSync(recursive: true));
      final store = _UploadingStore(root);
      await open(t, photoStore: store);
      await t.ensureVisible(find.text('初めてのカフェ'));
      await t.pumpAndSettle();
      await t.tap(find.text('初めてのカフェ'));
      await t.pumpAndSettle();
      const photo = 'a2.jpg';
      store.progress.value = {
        'm1': const PhotoUploadProgress(done: 1, total: 2, sending: 0.5),
      };
      store.pending.value = {photo: 0.5};
      await t.pumpAndSettle();
      // スクロールしても隠れないよう、画面の下 (Scaffold の下のバー) に出す
      final bar = find.byKey(const Key('photoUpload.m1'));
      expect(
        find.descendant(of: find.byType(PhotoActivityBar), matching: bar),
        findsOneWidget,
      );
      expect(find.text('写真を送っています 1 / 2'), findsOneWidget);
      // 線は枚数ではなく、送ったデータの量で伸ばす
      expect(
        t
            .widget<LinearProgressIndicator>(
              find.descendant(
                of: bar,
                matching: find.byType(LinearProgressIndicator),
              ),
            )
            .value,
        0.75,
      );
      expect(find.byKey(const Key('photoUnsent.$photo')), findsOneWidget);

      // 全部届いたら「2枚を送りました」にし、印を消す。3 秒で消える
      store.pending.value = const {};
      store.progress.value = {
        'm1': const PhotoUploadProgress(done: 2, total: 2),
      };
      store.progress.value = const {};
      await t.pumpAndSettle();
      expect(find.text('2枚を送りました'), findsOneWidget);
      expect(find.byKey(const Key('photoUnsent.$photo')), findsNothing);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.text('2枚を送りました'), findsNothing);
    },
  );

  testWidgets('思い出が 2 年以上にまたがるときは、年で絞り込める。どの見方にも効く', (t) async {
    await open(
      t,
      list: [
        memory('a', '今年', DateTime(2024, 5, 4), photos: ['a.jpg']),
        memory('b', '去年', DateTime(2023, 8, 10), photos: ['b.jpg']),
      ],
    );
    expect(find.byKey(const Key('memories.years')), findsOneWidget);
    expect(find.text('今年'), findsOneWidget);
    expect(find.text('去年'), findsOneWidget);

    await t.tap(find.byKey(const Key('memories.years')));
    await t.pumpAndSettle();
    await t.tap(find.text('2023年'));
    await t.pumpAndSettle();
    expect(find.text('2023年'), findsOneWidget);
    expect(find.text('今年'), findsNothing);
    expect(find.text('去年'), findsOneWidget);
    await show(t, 'アルバム');
    expect(find.bySemanticsLabel(RegExp('今年')), findsNothing);

    await t.tap(find.byKey(const Key('memories.years')));
    await t.pumpAndSettle();
    await t.tap(find.text('すべての年'));
    await t.pumpAndSettle();
    await show(t, 'タイムライン');
    expect(find.text('今年'), findsOneWidget);
  });

  testWidgets('小さい画面で文字を大きくしても検索、年、表示形式を選べる', (t) async {
    await open(
      t,
      list: [
        memory('new', '散歩', DateTime(2025)),
        memory('old', '海辺の散歩', DateTime(2024)),
      ],
    );
    t.view.physicalSize = const Size(320, 667) * t.view.devicePixelRatio;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('memories.years')));
    await t.pumpAndSettle();
    await t.tap(find.text('2024年'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('list.search')), '海辺');
    await t.pumpAndSettle();
    expect(find.text('海辺の散歩'), findsOneWidget);
    await t.tap(find.byKey(const Key('memories.view')));
    await t.pumpAndSettle();
    await t.tap(find.text('アルバム'));
    await t.pumpAndSettle();
    expect(find.text('条件に合う思い出に写真がありません。'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('思い出が 1 年分だけなら、年の絞り込みは出さない', (t) async {
    await open(t, list: [memory('a', '今年', DateTime(2024, 5, 4))]);
    expect(find.byKey(const Key('memories.years')), findsNothing);
  });

  group('思い出の写真をまとめて保存・共有・削除する', () {
    Future<void> openDetail(WidgetTester t) async {
      await t.ensureVisible(find.text('初めてのカフェ'));
      await t.pumpAndSettle();
      await t.tap(find.text('初めてのカフェ'));
      await t.pumpAndSettle();
      expect(find.byType(MemoryDetailScreen), findsOneWidget);
    }

    /// 保存や共有が終わるまで (写真を 1 枚ずつ開いて渡す) 待つ。
    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 5; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await t.pump();
      }
      await t.pumpAndSettle();
    }

    testWidgets('「端末に保存」は何も選ばずに始め、選んだ写真を思い出の日付で保存する。終わると選ぶのをやめる', (t) async {
      final library = FakePhotoLibrary();
      await open(t, library: library);
      await openDetail(t);
      // 右上には「選択」を置かない。写真の操作は「写真を足す」と並ぶ動詞のボタン
      expect(find.text('選択'), findsNothing);

      await t.ensureVisible(find.byKey(const Key('memory.savePhotos')));
      await t.tap(find.byKey(const Key('memory.savePhotos')));
      await t.pumpAndSettle();
      expect(find.text('0枚を選択'), findsOneWidget);
      expect(find.byKey(const Key('memory.photo.0.check')), findsNothing);
      expect(find.text('写真を押すと、選んだり外したりできます。'), findsOneWidget);
      // 選んでいるあいだは「写真を足す」を出さない
      expect(find.byKey(const Key('memory.addPhoto')), findsNothing);

      // 押しても大きく見る画面は開かず、選ぶだけ。もう一度押すと外す
      await t.tap(find.byKey(const Key('memory.photo.1')));
      await t.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsNothing);
      expect(find.text('1枚を端末に保存'), findsOneWidget);
      expect(find.byKey(const Key('memory.photo.1.check')), findsOneWidget);
      await t.tap(find.byKey(const Key('memory.photo.1')));
      await t.pumpAndSettle();
      // 何も選んでいなければ押せない
      expect(
        t
            .widget<ButtonStyleButton>(
              find.byKey(const Key('memory.selected.save')),
            )
            .onPressed,
        isNull,
      );
      await t.tap(find.text('すべて選択'));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('memory.selected.save')));
      await settle(t);
      // 思い出の中の順に、思い出の日の正午から 1 秒ずつずらして保存する
      expect(library.saved.map((p) => p.split('/').last), ['a1.jpg', 'a2.jpg']);
      expect(library.savedAt, [
        DateTime(2024, 4, 6, 12),
        DateTime(2024, 4, 6, 12, 0, 1),
      ]);
      expect(find.text('4月6日(土)の写真として、2枚を端末に保存しました'), findsOneWidget);
      expect(find.byKey(const Key('memory.savePhotos')), findsOneWidget);
      expect(find.byKey(const Key('memory.selectBar')), findsNothing);
    });

    testWidgets('長押しで選び始め、「すべて選択」してから共有する。× でやめられる', (t) async {
      final shared = <List<String>>[];
      await open(t, shared: shared);
      await openDetail(t);

      await t.longPress(find.byKey(const Key('memory.photo.1')));
      await t.pumpAndSettle();
      expect(find.text('1枚を選択'), findsOneWidget);
      await t.tap(find.text('すべて選択'));
      await t.pumpAndSettle();
      expect(find.text('2枚を選択'), findsOneWidget);
      expect(find.text('選択を解除'), findsOneWidget);

      await t.tap(find.byKey(const Key('memory.selected.share')));
      await settle(t);
      expect(shared, hasLength(1));
      expect(shared.single.map((p) => p.split('/').last), ['a1.jpg', 'a2.jpg']);

      await t.longPress(find.byKey(const Key('memory.photo.0')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.endSelect')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('memory.selectBar')), findsNothing);
    });

    testWidgets('選んだ写真を、確かめてから削除する。ほかの写真と項目は変わらない', (t) async {
      final root = Directory.systemTemp.createTempSync('photos');
      addTearDown(() => root.deleteSync(recursive: true));
      final repo = MemoryAppRepository(
        seededData(withPartner: true)
            .copyWith(places: places, memories: memories),
      );
      await open(t, repo: repo, photoRoot: root);
      await openDetail(t);

      await t.longPress(find.byKey(const Key('memory.photo.1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.selected.delete')));
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('1枚の写真を'), findsOneWidget);
      await t.runAsync(() async {
        await t.tap(find.widgetWithText(OutlinedButton, '削除'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await t.pump();
      // サーバーを待たずに選ぶのをやめ、下のバーで知らせる。一瞬で終わっても 0.8 秒は出す
      expect(find.byKey(const Key('memory.selectBar')), findsNothing);
      expect(find.text('1枚を削除しています'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 800));
      await t.pumpAndSettle();
      expect(find.text('1枚を削除しました'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.text('1枚を削除しました'), findsNothing);
      final m = repo.data!.memories.firstWhere((m) => m.id == 'm1');
      expect(m.photos, ['a1.jpg']);
      expect(m.title, '初めてのカフェ');
      expect(m.placeIds, ['cafe']);
    });

    testWidgets('全部を保存するときも「端末に保存」から。保存できなかった写真は選んだままにする', (t) async {
      final library = FakePhotoLibrary()
        ..resultFor = (path) => path.endsWith('a2.jpg')
            ? PhotoSaveResult.failed
            : PhotoSaveResult.saved;
      await open(t, library: library);
      await openDetail(t);
      // 「⋯」には、もう「写真をすべて保存」はない (思い出の編集・削除だけ)
      await t.tap(find.byKey(const Key('memory.more')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('memory.saveAll')), findsNothing);
      await t.tapAt(Offset.zero);
      await t.pumpAndSettle();

      await t.ensureVisible(find.byKey(const Key('memory.savePhotos')));
      await t.tap(find.byKey(const Key('memory.savePhotos')));
      await t.pumpAndSettle();
      // 選んでいるあいだは、上の大きな 1 枚も同じ一覧に並べ、題は隠す
      expect(find.text('初めてのカフェ'), findsNothing);
      await t.tap(find.text('すべて選択'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.selected.save')));
      await settle(t);
      expect(library.saved, hasLength(2));
      expect(find.text('1枚を端末に保存しました。1枚は保存できませんでした。'), findsOneWidget);
      // 保存できなかった 1 枚は選んだまま。もう一度押せば、その 1 枚だけを試せる
      expect(find.text('1枚を選択'), findsOneWidget);
      expect(find.byKey(const Key('memory.photo.1.check')), findsOneWidget);

      // 写真への追加が許されていなければ、そこで止めて案内する (選んだまま)
      library
        ..resultFor = null
        ..saveResult = PhotoSaveResult.denied
        ..saved.clear();
      await t.tap(find.byKey(const Key('memory.selected.save')));
      await settle(t);
      expect(library.saved, hasLength(1));
      expect(find.textContaining('写真への追加を許可'), findsOneWidget);
      expect(find.text('1枚を選択'), findsOneWidget);
    });

    testWidgets('大きく見る画面から、見ている 1 枚を共有できる', (t) async {
      final shared = <List<String>>[];
      await open(t, shared: shared);
      await openDetail(t);
      await t.tap(find.byKey(const Key('memory.photo.1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('photoViewer.share')));
      await settle(t);
      expect(shared.single.map((p) => p.split('/').last), ['a2.jpg']);
    });
  });
}

/// 送っている進み具合を、テストから決められる写真の置き場所。
class _UploadingStore extends LocalPhotoStore {
  _UploadingStore(super.root);

  final progress = ValueNotifier<Map<String, PhotoUploadProgress>>(const {});
  final pending = ValueNotifier<Map<String, double?>>(const {});

  @override
  ValueListenable<Map<String, PhotoUploadProgress>> get uploads => progress;

  @override
  ValueListenable<Map<String, double?>> get pendingPhotos => pending;
}
