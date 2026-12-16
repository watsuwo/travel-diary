// ホームの「相手の新着」(docs/DESIGN.md の「02 ホーム: 相手の新着」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/partner_news.dart';
import 'package:odekake_techo/ui/place_detail_screen.dart';

import '../support/fakes.dart';

Place place(String id, String by, DateTime at) => Place(
  updatedAt: at,
  id: id,
  name: 'ラーメン$id',
  tag: PlaceTag.food,
  addedBy: by,
  createdAt: at,
);

/// 思い出の日に残した思い出 ([createdAt] を変えれば、あとから残したことにできる)。
Memory memory(String id, String by, DateTime date, {DateTime? createdAt}) =>
    Memory(
      createdAt: createdAt ?? date,
      updatedAt: DateTime(2024),
      id: id,
      title: '思い出$id',
      date: date,
      createdBy: by,
    );

/// 今日は 2024-05-01 (水) 10:00 (fixedToday)。
AppData data() => seededData(withPartner: true).copyWith(
  places: [
    place('1', 'you', DateTime(2024, 5, 1, 9)), // 今日
    place('2', 'you', DateTime(2024, 4, 25, 23)), // 6 日前 (出す)
    place('3', 'you', DateTime(2024, 4, 24, 23)), // 7 日前 (出さない)
    place('4', 'me', DateTime(2024, 5, 1, 8)), // 自分が保存したもの
  ],
  memories: [
    memory('m1', 'you', DateTime(2024, 4, 29)),
    memory('m2', 'me', DateTime(2024, 4, 30)),
  ],
);

void main() {
  test('相手が 7 日以内に保存した場所と残した思い出を、新しい順に 3 つまで', () {
    final news = partnerNews(data(), fixedToday);
    expect([for (final n in news) n.id], ['1', 'm1', '2']);
    expect(news.first.kind, NewsKind.place);
  });

  test('思い出には写真 (いちばん目) を、場所にはタグを添える', () {
    final d = data();
    final withPhoto = d.copyWith(
      memories: [
        Memory(
          createdAt: DateTime(2024, 4, 29),
          updatedAt: DateTime(2024),
          id: 'm1',
          title: '思い出m1',
          date: DateTime(2024, 4, 29),
          createdBy: 'you',
          photos: ['p1.jpg', 'p2.jpg'],
        ),
        ...d.memories.skip(1),
      ],
    );
    final news = partnerNews(withPhoto, fixedToday);
    expect(news.firstWhere((n) => n.id == 'm1').photo, 'p1.jpg');
    expect(news.firstWhere((n) => n.id == '1').tag, PlaceTag.food);
    expect(news.firstWhere((n) => n.id == '1').photo, isNull);
  });

  test('相手がまだいない・解除したあとは出さない', () {
    expect(
      partnerNews(seededData().copyWith(places: data().places), fixedToday),
      isEmpty,
    );
    final d = data();
    final unpaired = d.copyWith(
      pair: d.pair!.unpair(by: 'you', at: fixedToday),
    );
    expect(partnerNews(unpaired, fixedToday), isEmpty);
  });

  testWidgets('ホームに相手の新着を出し、押すと詳細を開く', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    // 新着は、今日の質問・これから・やることより下にある
    await t.scrollUntilVisible(
      find.text('思い出を残しました(2日前)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('けんたの新着'), findsOneWidget);
    expect(find.text('保存しました(今日)'), findsOneWidget);
    expect(find.text('思い出を残しました(2日前)'), findsOneWidget);
    // 自分が保存したものは出さない
    expect(find.text('ラーメン4'), findsNothing);

    await t.ensureVisible(find.byKey(const Key('home.partnerNews.1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('home.partnerNews.1')));
    await t.pumpAndSettle();
    expect(find.byType(PlaceDetailScreen), findsOneWidget);
  });

  testWidgets('新着がなければカードを出さない', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(repo: MemoryAppRepository(seededData(withPartner: true))),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.partnerNews')), findsNothing);
  });
}
