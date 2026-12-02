// 保存シートで URL を入れると、名前を読み取って入れる (Firebase につないだ版)。
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/place_previewer.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/place_preview.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Future<void> openSaveSheet(WidgetTester t, List<Override> overrides) async {
  await t.pumpWidget(testApp(overrides));
  await t.pumpAndSettle();
  await openTab(t, '行きたい');
  await t.tap(find.byKey(const Key('places.add')));
  await t.pumpAndSettle();
}

String fieldText(WidgetTester t, String key) =>
    t.widget<TextField>(find.byKey(Key(key))).controller!.text;

void main() {
  late List<String> asked;
  late MemoryAppRepository repo;

  setUp(() {
    asked = [];
    repo = MemoryAppRepository(seededData());
  });

  List<Override> overrides(PlacePreviewer? previewer) => [
    ...testOverrides(repo: repo),
    placePreviewerProvider.overrideWithValue(previewer),
  ];

  Future<PlacePreview> found(String url) async {
    asked.add(url);
    return const PlacePreview(
      title: '喫茶 ふたり',
      siteName: '食べログ',
      location: PlaceLocation(35.67, 139.77),
    );
  }

  testWidgets('説明文ごと貼った URL から名前を読み、URL の欄は URL だけにする', (t) async {
    await openSaveSheet(t, overrides(found));
    await t.enterText(
      find.byKey(const Key('save.url')),
      'ここ行きたい https://tabelog.com/a/',
    );
    await t.pump(const Duration(milliseconds: 700));
    await t.pumpAndSettle();

    expect(asked, ['https://tabelog.com/a/']);
    expect(fieldText(t, 'save.name'), '喫茶 ふたり');
    expect(fieldText(t, 'save.url'), 'https://tabelog.com/a/');

    // タグは、はじめは選ばれていない
    await t.tap(find.byKey(const Key('save.tag.food')));
    await t.pump();
    await t.tap(find.byKey(const Key('save.submit')));
    await t.pumpAndSettle();
    final place = repo.data!.places.single;
    expect(place.name, '喫茶 ふたり');
    expect(place.url, 'https://tabelog.com/a/');
    // 読み取った位置も保存する
    expect(place.location, const PlaceLocation(35.67, 139.77));
  });

  testWidgets('先に打った名前は書き換えない (読みにも行かない)', (t) async {
    await openSaveSheet(t, overrides(found));
    await t.enterText(find.byKey(const Key('save.name')), '海辺のカフェ');
    await t.enterText(
      find.byKey(const Key('save.url')),
      'https://tabelog.com/a/',
    );
    await t.pump(const Duration(milliseconds: 700));
    await t.pumpAndSettle();

    expect(asked, isEmpty);
    expect(fieldText(t, 'save.name'), '海辺のカフェ');
  });

  testWidgets('読めなかったら、手で入れるよう知らせる', (t) async {
    await openSaveSheet(
      t,
      overrides((url) async => throw Exception('unavailable')),
    );
    await t.enterText(
      find.byKey(const Key('save.url')),
      'https://example.com/',
    );
    await t.pump(const Duration(milliseconds: 700));
    await t.pumpAndSettle();

    expect(fieldText(t, 'save.name'), isEmpty);
    expect(find.text('名前を読み取れませんでした。手で入力してください。'), findsOneWidget);
  });

  testWidgets('サーバーにつないでいない版では読み取らない', (t) async {
    await openSaveSheet(t, overrides(null));
    await t.enterText(
      find.byKey(const Key('save.url')),
      'https://tabelog.com/a/',
    );
    await t.pump(const Duration(milliseconds: 700));
    await t.pumpAndSettle();

    expect(fieldText(t, 'save.name'), isEmpty);
    expect(find.text('名前を読み取れませんでした。手で入力してください。'), findsNothing);
  });

  testWidgets('URL から位置が読めたら場所名を出す。地図で決め直すと、その位置で保存する', (t) async {
    await openSaveSheet(t, overrides(found));
    await t.enterText(
      find.byKey(const Key('save.url')),
      'https://tabelog.com/a/',
    );
    await t.pump(const Duration(milliseconds: 700));
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('save.location')),
        matching: find.text('喫茶 ふたり'),
      ),
      findsOneWidget,
    );

    await t.tap(find.byKey(const Key('save.location')));
    await t.pumpAndSettle();
    expect(find.text('「喫茶 ふたり」の位置を地図で押してください。'), findsOneWidget);
    await t.tap(find.byKey(const Key('map.tap')));
    await t.pump();
    await t.tap(find.byKey(const Key('mapPick.save')));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('save.tag.food')));
    await t.pump();
    await t.tap(find.byKey(const Key('save.submit')));
    await t.pumpAndSettle();
    expect(repo.data!.places.single.location, fakeMapTapLocation);
    expect(repo.data!.places.single.address, '');
  });

  testWidgets('住所の欄はなく、位置は地図で選ぶ (なくてもよい)', (t) async {
    await openSaveSheet(t, overrides(null));
    expect(find.text('住所・エリア'), findsNothing);
    expect(find.text('地図で選ぶ'), findsOneWidget);
    await t.enterText(find.byKey(const Key('save.name')), '海辺のカフェ');
    await t.tap(find.byKey(const Key('save.tag.food')));
    await t.pump();
    await t.tap(find.byKey(const Key('save.submit')));
    await t.pumpAndSettle();
    expect(repo.data!.places.single.location, isNull);
  });
}
