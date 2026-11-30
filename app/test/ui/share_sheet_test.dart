// 共有シートで届いた URL・文から、行きたい場所を保存する。
import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/place_previewer.dart';
import 'package:odekake_techo/data/share_receiver.dart';
import 'package:odekake_techo/domain/place_preview.dart';

import '../support/fakes.dart';

String fieldText(WidgetTester t, String key) =>
    t.widget<TextField>(find.byKey(Key(key))).controller!.text;

void main() {
  late StreamController<String> shares;
  late List<String> asked;

  setUp(() {
    shares = StreamController<String>();
    asked = [];
  });
  tearDown(() => shares.close());

  List<Override> overrides(MemoryAppRepository repo) => [
    ...testOverrides(repo: repo),
    sharedTextsProvider.overrideWithValue(() => shares.stream),
    placePreviewerProvider.overrideWithValue((url) async {
      asked.add(url);
      return const PlacePreview(title: '喫茶 ふたり', siteName: 'Google Maps');
    }),
  ];

  testWidgets('共有された URL で保存シートが開き、名前を読み取って保存できる', (t) async {
    final repo = MemoryAppRepository(seededData());
    await t.pumpWidget(testApp(overrides(repo)));
    await t.pumpAndSettle();

    shares.add('喫茶 ふたり\nhttps://maps.app.goo.gl/AbCd');
    await t.pumpAndSettle();

    // 「行きたい」タブにして保存シートを開き、URL だけを入れてすぐ読み取る
    expect(find.byKey(const Key('places.add')), findsOneWidget);
    expect(asked, ['https://maps.app.goo.gl/AbCd']);
    expect(fieldText(t, 'save.url'), 'https://maps.app.goo.gl/AbCd');
    expect(fieldText(t, 'save.name'), '喫茶 ふたり');

    // タグは、はじめは選ばれていない
    await t.tap(find.byKey(const Key('save.tag.food')));
    await t.pump();
    await t.tap(find.byKey(const Key('save.submit')));
    await t.pumpAndSettle();
    final place = repo.data!.places.single;
    expect(place.name, '喫茶 ふたり');
    expect(place.url, 'https://maps.app.goo.gl/AbCd');
  });

  testWidgets('URL のない文は、短ければ名前に入れ、長ければ使わない', (t) async {
    final repo = MemoryAppRepository(seededData());
    await t.pumpWidget(testApp(overrides(repo)));
    await t.pumpAndSettle();

    shares.add('駅前のパン屋');
    await t.pumpAndSettle();
    expect(asked, isEmpty);
    expect(fieldText(t, 'save.url'), isEmpty);
    expect(fieldText(t, 'save.name'), '駅前のパン屋');
  });

  testWidgets('URL のない長い文は、名前に入れない', (t) async {
    final repo = MemoryAppRepository(seededData());
    await t.pumpWidget(testApp(overrides(repo)));
    await t.pumpAndSettle();

    shares.add('駅前のパン屋さん、日曜もやってるらしいから今度の休みに行ってみない？');
    await t.pumpAndSettle();
    expect(fieldText(t, 'save.name'), isEmpty);
  });

  testWidgets('ペアを解除したあとは、共有されても保存シートを開かない', (t) async {
    final data = seededData();
    final repo = MemoryAppRepository(
      data.copyWith(
        pair: data.pair!.unpair(by: 'me', at: DateTime(2024, 4, 30)),
      ),
    );
    await t.pumpWidget(testApp(overrides(repo)));
    await t.pumpAndSettle();

    shares.add('https://tabelog.com/a/');
    await t.pumpAndSettle();

    expect(find.byKey(const Key('save.url')), findsNothing);
    expect(repo.data!.places, isEmpty);
  });
}
