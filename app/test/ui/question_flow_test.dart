// 答え合わせの質問 (docs/DESIGN.md「答え合わせの質問」) を画面で通す。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';

/// 質問のカードは、ホームのほかのカードより下にある。見えるところまでスクロールする。
Future<void> _showQuestion(WidgetTester t) async {
  await t.scrollUntilVisible(
    find.byKey(const Key('home.question')),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await t.pumpAndSettle();
}

Future<void> _answer(WidgetTester t, String text) async {
  await t.ensureVisible(find.byKey(const Key('question.answer')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('question.answer')));
  await t.pumpAndSettle();
  await t.enterText(find.byKey(const Key('question.field')), text);
  await t.pump();
  await t.tap(find.byKey(const Key('question.submit')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('ホームの今日の質問に答えると、相手を待っている状態になる', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await _showQuestion(t);

    expect(find.text('今日の質問'), findsOneWidget);
    expect(find.text('子どもの頃の旅行で、いちばん覚えている場所は？'), findsOneWidget);
    await _answer(t, ' 白浜の海 ');

    expect(find.text('白浜の海'), findsOneWidget);
    expect(find.text('けんたの答えを待っています'), findsOneWidget);
    expect(find.byKey(const Key('question.answer')), findsNothing);
    final saved = repo.data!.answers.single;
    expect((saved.questionId, saved.uid, saved.text), ('q001', 'me', '白浜の海'));
    expect(repo.data!.questionProgress['q001'], {'me': DateTime(2024, 5, 1)});
  });

  testWidgets('相手が先に答えていたら、答えると答え合わせになり、相手の答えを行きたいに入れられる', (t) async {
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        questionProgress: {
          'q001': {'you': DateTime(2024, 4, 30)},
        },
        // 端末の中に保存する版のテスト用に、相手の答えも入れておく (画面は答えるまで出さない)
        answers: [
          Answer(
            questionId: 'q001',
            uid: 'you',
            text: '白浜',
            answeredAt: DateTime(2024, 4, 30, 21),
          ),
        ],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await _showQuestion(t);

    expect(find.text('けんたはもう答えました。答えると、けんたの答えを見られます。'), findsOneWidget);
    expect(find.text('白浜'), findsNothing);

    await _answer(t, 'おばあちゃんちの近くの川');
    expect(find.text('今日の答え合わせ'), findsOneWidget);
    expect(find.text('おばあちゃんちの近くの川'), findsOneWidget);
    expect(find.text('白浜'), findsOneWidget);
    // 自分の答えには、呼び名でなく「自分」と付ける
    expect(find.text('自分'), findsOneWidget);
    expect(find.text('さき'), findsNothing);
    expect(find.text('次の質問は明日'), findsOneWidget);

    await t.ensureVisible(find.byKey(const Key('question.addToPlaces')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('question.addToPlaces')));
    await t.pumpAndSettle();
    final name = t.widget<TextField>(find.byKey(const Key('save.name')));
    expect(name.controller!.text, '白浜');
    // タグは、はじめは選ばれていない
    await t.tap(find.byKey(const Key('save.tag.food')));
    await t.pump();
    await t.tap(find.byKey(const Key('save.submit')));
    await t.pumpAndSettle();
    expect(repo.data!.places.single.name, '白浜');
  });

  testWidgets('これまでの質問に、答え合わせが済んだ質問とふたりの答えが出る', (t) async {
    Answer a(String q, String uid, String text) => Answer(
      questionId: q,
      uid: uid,
      text: text,
      answeredAt: DateTime(2024, 4, 29),
    );
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        questionProgress: {
          'q001': {'me': DateTime(2024, 4, 29), 'you': DateTime(2024, 4, 29)},
        },
        answers: [a('q001', 'me', '川'), a('q001', 'you', '海')],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await _showQuestion(t);

    // 4/29 に答え終えたので、5/1 は 2 問目
    expect(find.text('休みの日の理想の朝ごはんは？'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('question.history')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('question.history')));
    await t.pumpAndSettle();
    expect(find.text('これまでの質問'), findsOneWidget);
    expect(find.text('子どもの頃の旅行で、いちばん覚えている場所は？'), findsOneWidget);
    expect(find.text('川'), findsOneWidget);
    expect(find.text('海'), findsOneWidget);
    expect(find.byKey(const Key('question.addToPlaces')), findsOneWidget);
  });

  testWidgets('英語でも質問と案内が出る', (t) async {
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        questionProgress: {
          'q001': {'you': DateTime(2024, 4, 30)},
        },
      ),
    );
    await t.pumpWidget(
      testApp(testOverrides(repo: repo), locale: const Locale('en')),
    );
    await t.pumpAndSettle();
    await _showQuestion(t);
    // 相手が先に答えていたら、「今日の質問」の代わりに、相手が答えたことを出す
    expect(
      find.text('What place do you remember most from a childhood trip?'),
      findsOneWidget,
    );
    expect(find.text('けんた has answered. Answer to see it.'), findsOneWidget);
  });
}
