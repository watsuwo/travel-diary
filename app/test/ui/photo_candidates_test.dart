// 思い出にするときの、その日の写真の候補 (docs/DESIGN.md の「08 思い出にする: その日の写真の候補」)。
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/nearby_places.dart';
import 'package:odekake_techo/data/photo_library.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/photo_candidates.dart';
import 'package:odekake_techo/ui/make_memory_screen.dart';

import '../support/fakes.dart';

/// 鎌倉の海辺のカフェ (行きたい場所の位置)。
const cafe = PlaceLocation(35.3070, 139.5500);

/// カフェから 500m・5km の位置。
const nearCafe = PlaceLocation(35.3110, 139.5530);
const farAway = PlaceLocation(35.3500, 139.5500);

final plan = Plan(
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  id: 'plan1',
  title: '海辺のカフェ',
  date: DateTime(2024, 5, 4),
  createdBy: 'me',
  placeIds: ['p1'],
);

final place = Place(
  updatedAt: DateTime(2024, 4, 1),
  id: 'p1',
  name: '海辺のカフェ',
  tag: PlaceTag.food,
  addedBy: 'me',
  createdAt: DateTime(2024, 4, 1),
  location: cafe,
);

/// 5/4 に撮った 3 枚 (朝の駅・昼のカフェ・夜の駅) と、5/3 の 1 枚。
List<PhotoCandidate> photos() => [
  PhotoCandidate(
    id: 'morning',
    takenAt: DateTime(2024, 5, 4, 9),
    location: farAway,
  ),
  PhotoCandidate(
    id: 'cafe',
    takenAt: DateTime(2024, 5, 4, 13),
    location: nearCafe,
  ),
  PhotoCandidate(id: 'night', takenAt: DateTime(2024, 5, 4, 20)),
  PhotoCandidate(id: 'dayBefore', takenAt: DateTime(2024, 5, 3, 12)),
];

class _SlowLibrary extends FakePhotoLibrary {
  _SlowLibrary(List<PhotoCandidate> allPhotos) : super(photos: allPhotos);

  final pending = Completer<List<PhotoCandidate>>();

  @override
  Future<List<PhotoCandidate>> photosOn(DateTime day) =>
      day == plan.date ? pending.future : super.photosOn(day);
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('candidates'));
  tearDown(() => tmp.deleteSync(recursive: true));

  Map<String, String> files() => {
    for (final id in ['morning', 'cafe', 'night', 'dayBefore'])
      id: (File('${tmp.path}/$id.jpg')..writeAsBytesSync([1, 2, 3])).path,
  };

  Future<MemoryAppRepository> open(
    WidgetTester t,
    FakePhotoLibrary library, {
    Plan? fromPlan,
    NearbyPlaceSearch? nearbySearch,
  }) async {
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(places: [place], plans: [plan]),
    );
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: repo,
          photoLibrary: library,
          photoRoot: tmp,
          now: DateTime(2024, 5, 6),
          nearbySearch: nearbySearch,
        ),
      ),
    );
    await t.pumpAndSettle();
    final nav = Navigator.of(t.element(find.byKey(const Key('home.hero'))));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => MakeMemoryScreen(fromPlan: fromPlan),
      ),
    );
    await t.pumpAndSettle();
    return repo;
  }

  testWidgets('予定から思い出にすると、押したときに許可を求め、その日の写真を場所の近くから並べる', (t) async {
    final library = FakePhotoLibrary(photos: photos(), files: files());
    await open(t, library, fromPlan: plan);
    // 開いただけでは許可を聞かない
    expect(library.requests, 0);
    expect(find.text('5月4日(土)の写真'), findsOneWidget);

    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pumpAndSettle();
    expect(library.requests, 1);
    expect(library.asked, [DateTime(2024, 5, 4)]);

    // カフェの近く → そのほかは時刻の順。前の日の写真は出さない
    final shown = [
      for (final e
          in find
              .byWidgetPredicate(
                (w) =>
                    w.key is ValueKey<String> &&
                    (w.key! as ValueKey<String>).value.startsWith(
                      'memory.candidate.',
                    ),
              )
              .evaluate())
        (e.widget.key! as ValueKey<String>).value.replaceFirst(
          'memory.candidate.',
          '',
        ),
    ];
    expect(shown, ['cafe', 'morning', 'night']);
  });

  testWidgets('写真の追加と取り消しは同じ位置にあり、拡大と取り消しは48四方で押せる', (t) async {
    final library = FakePhotoLibrary(photos: photos(), files: files());
    await open(t, library, fromPlan: plan);
    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pumpAndSettle();
    final photo = find.byKey(const Key('memory.candidate.cafe'));
    final add = find.descendant(of: photo, matching: find.byIcon(Icons.add));
    final offset = t.getCenter(add) - t.getTopRight(photo);
    expect(
      t.getSize(find.byKey(const Key('memory.preview.cafe'))),
      const Size.square(48),
    );
    await t.tap(add);
    await t.pumpAndSettle();
    final chosen = find.byKey(const Key('memory.chosen.cafe'));
    final close = find.descendant(
      of: chosen,
      matching: find.byIcon(Icons.close),
    );
    expect(t.getCenter(close) - t.getTopRight(chosen), offset);
    expect(
      t.getSize(find.descendant(of: chosen, matching: find.byType(IconButton))),
      const Size.square(48),
    );
  });

  testWidgets('候補を全部選んだら、そう書く', (t) async {
    final library = FakePhotoLibrary(photos: photos(), files: files());
    await open(t, library, fromPlan: plan);
    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pumpAndSettle();
    for (final id in ['cafe', 'morning', 'night']) {
      await t.tap(find.byKey(Key('memory.candidate.$id')));
      await t.pump();
    }
    expect(
      find.byKey(const Key('memory.candidates.allChosen')),
      findsOneWidget,
    );
    expect(find.text('その日の写真は、すべて選びました。'), findsOneWidget);
  });

  testWidgets('選んだ写真だけを思い出に残す', (t) async {
    final library = FakePhotoLibrary(photos: photos(), files: files());
    final repo = await open(t, library, fromPlan: plan);
    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('memory.candidate.cafe')));
    await t.tap(find.byKey(const Key('memory.candidate.night')));
    // 押した写真は「残す写真」に移る (候補には残らない)。そこの「×」で外すと、候補に戻る
    await t.tap(find.byKey(const Key('memory.candidate.morning')));
    await t.pump();
    expect(find.byKey(const Key('memory.candidate.morning')), findsNothing);
    expect(find.byKey(const Key('memory.chosen.morning')), findsOneWidget);
    await t.tap(
      find.descendant(
        of: find.byKey(const Key('memory.chosen.morning')),
        matching: find.byIcon(Icons.close),
      ),
    );
    await t.pump();
    expect(find.byKey(const Key('memory.candidate.morning')), findsOneWidget);
    expect(find.byKey(const Key('memory.chosen.morning')), findsNothing);
    // 写真のファイルを写すのは本物のファイルの操作なので、本物の時間で待つ (混んでいても落ちないよう、最大 10 秒)
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('memory.save')));
      for (var i = 0; i < 500 && repo.data!.memories.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await t.pumpAndSettle();

    final memory = repo.data!.memories.single;
    expect(memory.planId, 'plan1');
    expect(memory.photos, hasLength(2));
  });

  Future<void> changeDay(WidgetTester t) async {
    await t.tap(find.byKey(const Key('memory.date')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const Key('calendar.day.5-3')));
    await t.pump();
    await t.tap(find.byKey(const Key('diary.date.done')));
    await t.pumpAndSettle();
  }

  testWidgets('日付を変えるとその日の候補に切り替わり、先に選んだ写真も残せる', (t) async {
    final library = FakePhotoLibrary(photos: photos(), files: files());
    final repo = await open(t, library, fromPlan: plan);
    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('memory.candidate.cafe')));
    await t.pumpAndSettle();
    await changeDay(t);
    expect(library.asked, [plan.date, DateTime(2024, 5, 3)]);
    expect(find.text('5月3日(金)の写真'), findsOneWidget);
    expect(find.byKey(const Key('memory.candidate.cafe')), findsNothing);
    expect(find.byKey(const Key('memory.chosen.cafe')), findsOneWidget);
    await t.tap(find.byKey(const Key('memory.candidate.dayBefore')));
    await t.pump();
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('memory.save')));
      for (var i = 0; i < 500 && repo.data!.memories.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await t.pumpAndSettle();
    expect(repo.data!.memories.single.date, DateTime(2024, 5, 3));
    expect(repo.data!.memories.single.photos, hasLength(2));
  });

  testWidgets('前の日付の読み込みが後から終わっても、新しい日付の候補を保つ', (t) async {
    final library = _SlowLibrary(photos());
    await open(t, library, fromPlan: plan);
    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pump();
    await changeDay(t);
    library.pending.complete(photos().take(3).toList());
    await t.pumpAndSettle();
    expect(find.byKey(const Key('memory.candidate.dayBefore')), findsOneWidget);
    expect(find.byKey(const Key('memory.candidate.cafe')), findsNothing);
  });

  testWidgets('候補の写真は、何枚目かを読み上げる', (t) async {
    final handle = t.ensureSemantics();
    final library = FakePhotoLibrary(photos: photos(), files: files());
    await open(t, library, fromPlan: plan);
    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pumpAndSettle();
    expect(
      t.getSemantics(find.byKey(const Key('memory.candidate.cafe'))),
      isSemantics(label: '1枚目の写真', isButton: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('その日の写真がなければ、そう書く', (t) async {
    final library = FakePhotoLibrary(photos: [photos().last]);
    await open(t, library, fromPlan: plan);
    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pumpAndSettle();
    expect(find.text('その日の写真はありません。'), findsOneWidget);
    // ほかの写真は選べる
    expect(find.byTooltip('ほかの写真を選ぶ'), findsOneWidget);
  });

  testWidgets('断られたら、設定を開けるようにする', (t) async {
    final library = FakePhotoLibrary(
      access: PhotoAccess.denied,
      photos: photos(),
    );
    await open(t, library, fromPlan: plan);
    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pumpAndSettle();
    expect(find.text('写真へのアクセスが許可されていません。'), findsOneWidget);
    expect(library.asked, isEmpty);
    await t.tap(find.byKey(const Key('memory.candidates.settings')));
    expect(library.settingsOpened, 1);
  });

  testWidgets('予定のない思い出と、候補を出せない端末 (Android) では出さない', (t) async {
    await open(t, FakePhotoLibrary(photos: photos()));
    expect(find.byKey(const Key('memory.candidates.show')), findsNothing);
    expect(find.byTooltip('写真を選ぶ'), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    await open(
      t,
      FakePhotoLibrary(supported: false, photos: photos()),
      fromPlan: plan,
    );
    expect(find.byKey(const Key('memory.candidates.show')), findsNothing);
  });

  test('並べ方: 場所の 1km 以内を先に、そのほかは撮った時刻の順。場所がなければ時刻の順', () {
    expect(distanceMeters(cafe, nearCafe), lessThan(1000));
    expect(distanceMeters(cafe, farAway), greaterThan(4000));
    final ps = photos().take(3).toList();
    expect(
      [for (final p in rankCandidates(ps, near: cafe)) p.id],
      ['cafe', 'morning', 'night'],
    );
    expect(
      [for (final p in rankCandidates(ps)) p.id],
      ['morning', 'cafe', 'night'],
    );
  });

  testWidgets('候補は選ぶ前に大きく開け、そこから残す写真に入れられる', (t) async {
    final library = FakePhotoLibrary(photos: photos(), files: files());
    await open(t, library, fromPlan: plan);
    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pumpAndSettle();
    // 閉じたら、候補のまま
    await t.tap(find.byKey(const Key('memory.preview.cafe')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('memory.preview.add')), findsOneWidget);
    await t.tap(find.text('閉じる'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('memory.candidate.cafe')), findsOneWidget);
    // 「残す写真に追加」で、残す写真に移る
    await t.tap(find.byKey(const Key('memory.preview.cafe')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('memory.preview.add')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('memory.candidate.cafe')), findsNothing);
    expect(find.byKey(const Key('memory.chosen.cafe')), findsOneWidget);
  });

  testWidgets('写真を撮った近くの行きたい場所を札で出し、押すと行った場所に入る', (t) async {
    final library = FakePhotoLibrary(photos: photos(), files: files());
    // 朝の写真を撮った駅の近くの場所と、遠くの場所を足す (カフェは予定に入っているので出さない)
    final station = Place(
      updatedAt: DateTime(2024, 4, 2),
      id: 'station',
      name: '鎌倉駅',
      tag: PlaceTag.sightseeing,
      addedBy: 'me',
      createdAt: DateTime(2024, 4, 2),
      location: const PlaceLocation(35.3505, 139.5502),
    );
    final tokyo = Place(
      updatedAt: DateTime(2024, 4, 2),
      id: 'tokyo',
      name: '東京タワー',
      tag: PlaceTag.sightseeing,
      addedBy: 'me',
      createdAt: DateTime(2024, 4, 2),
      location: const PlaceLocation(35.6586, 139.7454),
    );
    final repo = await open(t, library, fromPlan: plan);
    await repo.addPlace(station);
    await repo.addPlace(tokyo);
    await t.pumpAndSettle();
    // 写真を読む前は出さない
    expect(find.byKey(const Key('memory.nearby')), findsNothing);

    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pumpAndSettle();
    expect(find.text('写真を撮った近くの場所'), findsOneWidget);
    expect(find.byKey(const Key('memory.nearby.station')), findsOneWidget);
    expect(find.byKey(const Key('memory.nearby.tokyo')), findsNothing);
    expect(find.byKey(const Key('memory.nearby.p1')), findsNothing);

    await t.ensureVisible(find.byKey(const Key('memory.nearby.station')));
    await t.tap(find.byKey(const Key('memory.nearby.station')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('memory.placeChip.station')), findsOneWidget);
    // 入れた場所の札は消え、ほかになければ見出しごと出さない
    expect(find.byKey(const Key('memory.nearby')), findsNothing);
  });

  test('placesNearPhotos: 300m 以内で撮った写真の多い順、同じなら近い順。選んである場所と位置のない場所は除く', () {
    Place at(String id, PlaceLocation? loc) => Place(
      updatedAt: DateTime(2024),
      id: id,
      name: id,
      tag: PlaceTag.food,
      addedBy: 'me',
      createdAt: DateTime(2024),
      location: loc,
    );
    final shots = [
      PhotoCandidate(id: '1', takenAt: DateTime(2024), location: cafe),
      PhotoCandidate(id: '2', takenAt: DateTime(2024), location: cafe),
      PhotoCandidate(id: '3', takenAt: DateTime(2024), location: farAway),
      PhotoCandidate(id: '4', takenAt: DateTime(2024)),
    ];
    final places = [
      at('far', farAway),
      at('cafe', cafe),
      at('near500', nearCafe),
      at('none', null),
    ];
    expect(placesNearPhotos(shots, places).map((p) => p.id), ['cafe', 'far']);
    expect(
      placesNearPhotos(shots, places, exclude: {'cafe'}).map((p) => p.id),
      ['far'],
    );
    expect(placesNearPhotos(shots, places, limit: 1).map((p) => p.id), [
      'cafe',
    ]);
    expect(placesNearPhotos(const [], places), isEmpty);
  });

  testWidgets('行きたい場所から離れて撮った写真は、近くの施設を探して出し、押して保存すると行きたい場所にも入る', (t) async {
    final library = FakePhotoLibrary(photos: photos(), files: files());
    final asked = <PlaceLocation>[];
    Future<List<NearbyPlace>> search(
      PlaceLocation at, {
      double radius = 100,
    }) async {
      asked.add(at);
      return [
        // もう保存してある名前は出さず、次に近いものを出す
        (
          name: '海辺のカフェ',
          location: at,
          address: '',
          tag: PlaceTag.food,
          distance: 10,
        ),
        (
          name: '鶴岡八幡宮',
          location: const PlaceLocation(35.3500, 139.5501),
          address: '神奈川県鎌倉市雪ノ下',
          tag: PlaceTag.sightseeing,
          distance: 30,
        ),
      ];
    }

    final repo = await open(t, library, fromPlan: plan, nearbySearch: search);
    await t.tap(find.byKey(const Key('memory.candidates.show')));
    await t.pumpAndSettle();
    // カフェの近く (500m。300m より外) と朝の駅で撮った写真の場所を探す。位置のない写真は数えない
    expect(asked, unorderedEquals([nearCafe, farAway]));
    expect(find.text('写真を撮った近くの場所'), findsOneWidget);
    expect(find.text('鶴岡八幡宮'), findsOneWidget);
    // 同じ名前は 1 つだけ (2 か所とも鶴岡八幡宮が見つかった)
    expect(find.byKey(const Key('memory.nearbyNew.1')), findsNothing);

    await t.ensureVisible(find.byKey(const Key('memory.nearbyNew.0')));
    await t.tap(find.byKey(const Key('memory.nearbyNew.0')));
    await t.pumpAndSettle();
    // 行った場所の札には出るが、思い出を保存するまで行きたい場所には入れない
    expect(find.widgetWithText(InputChip, '鶴岡八幡宮'), findsOneWidget);
    expect(find.byKey(const Key('memory.nearbyNew.0')), findsNothing);
    expect(repo.data!.places.where((p) => p.name == '鶴岡八幡宮'), isEmpty);

    await t.ensureVisible(find.byKey(const Key('memory.save')));
    await t.tap(find.byKey(const Key('memory.save')));
    await t.pumpAndSettle();
    final saved = repo.data!.places.singleWhere((p) => p.name == '鶴岡八幡宮');
    expect(saved.tag, PlaceTag.sightseeing);
    expect(saved.address, '神奈川県鎌倉市雪ノ下');
    expect(repo.data!.memories.last.placeIds, contains(saved.id));
  });

  test('photoSpots・unsavedPhotoSpots: 写真の場所を 150m ごとにまとめ、行きたい場所から 300m より遠い場所だけを残す', () {
    PhotoCandidate shot(String id, PlaceLocation? at) =>
        PhotoCandidate(id: id, takenAt: DateTime(2024), location: at);
    final shots = [
      shot('1', farAway),
      shot('2', cafe),
      shot('3', const PlaceLocation(35.3071, 139.5501)),
      shot('4', null),
    ];
    final spots = photoSpots(shots);
    expect(spots.map((s) => s.count), [2, 1]);
    expect(spots.first.center, cafe);
    expect(unsavedPhotoSpots(shots, [place]).map((s) => s.center), [farAway]);
    expect(unsavedPhotoSpots(shots, const []), hasLength(2));
    expect(unsavedPhotoSpots(shots, const [], limit: 1), hasLength(1));
  });

  test('施設の種類を、行きたい場所のタグにする', () {
    expect(tagForPoiCategory('MKPOICategoryCafe'), PlaceTag.food);
    expect(tagForPoiCategory('MKPOICategoryStore'), PlaceTag.shop);
    expect(tagForPoiCategory('MKPOICategoryMuseum'), PlaceTag.sightseeing);
    expect(tagForPoiCategory('MKPOICategoryBeach'), PlaceTag.nature);
    expect(tagForPoiCategory('MKPOICategoryHotel'), PlaceTag.trip);
    expect(tagForPoiCategory('MKPOICategoryPublicTransport'), isNull);
    expect(tagForPoiCategory(''), isNull);
  });
}
