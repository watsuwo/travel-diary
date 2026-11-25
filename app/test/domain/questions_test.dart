import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/export.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/questions.dart';

final _pair = Pair(
  id: 'pair',
  members: const ['me', 'you'],
  names: const {'me': 'さき', 'you': 'けんた'},
  startedOn: DateTime(2024, 4, 1),
  inviteCode: 'ABC234',
);

AppData _data({
  Map<String, Map<String, DateTime>> progress = const {},
  List<Answer> answers = const [],
  Pair? pair,
}) => AppData(
  uid: 'me',
  pair: pair ?? _pair,
  questionProgress: progress,
  answers: answers,
);

Answer _answer(String q, String uid, String text) => Answer(
  questionId: q,
  uid: uid,
  text: text,
  answeredAt: DateTime(2024, 5, 1, 20),
);

final _may1 = DateTime(2024, 5, 1, 10);

void main() {
  group('todayQuestion', () {
    test('はじめは 1 問目を、まだふたりとも答えていない状態で出す', () {
      final t = todayQuestion(_data(), _may1)!;
      expect(t.question.id, 'q001');
      expect(t.stage, QuestionStage.open);
    });

    test('相手だけ答えた・自分だけ答えたの状態を見分ける', () {
      expect(
        todayQuestion(
          _data(
            progress: {
              'q001': {'you': DateTime(2024, 5, 1)},
            },
          ),
          _may1,
        )!.stage,
        QuestionStage.partnerAnswered,
      );
      expect(
        todayQuestion(
          _data(
            progress: {
              'q001': {'me': DateTime(2024, 4, 28)},
            },
          ),
          _may1,
        )!.stage,
        QuestionStage.waitingPartner,
      );
    });

    test('ふたりが答え終えた日は答え合わせを出し、次の質問は翌日に出す', () {
      final data = _data(
        progress: {
          'q001': {'me': DateTime(2024, 4, 30), 'you': DateTime(2024, 5, 1)},
        },
      );
      final today = todayQuestion(data, _may1)!;
      expect(today.question.id, 'q001');
      expect(today.stage, QuestionStage.revealed);

      final tomorrow = todayQuestion(data, DateTime(2024, 5, 2, 7))!;
      expect(tomorrow.question.id, 'q002');
      expect(tomorrow.stage, QuestionStage.open);
    });

    test('答え終えた日は、ふたりの答えた日のうち遅いほう', () {
      // 自分は 5/1、相手は 4/29 に答えた → 5/1 に答え終えた
      final data = _data(
        progress: {
          'q001': {'me': DateTime(2024, 5, 1), 'you': DateTime(2024, 4, 29)},
        },
      );
      expect(todayQuestion(data, _may1)!.stage, QuestionStage.revealed);
    });

    test('何日も空いても、たまらずに次の 1 問だけを出す', () {
      final data = _data(
        progress: {
          'q001': {'me': DateTime(2024, 4, 1), 'you': DateTime(2024, 4, 1)},
          'q002': {'me': DateTime(2024, 4, 2), 'you': DateTime(2024, 4, 2)},
        },
      );
      final t = todayQuestion(data, _may1)!;
      expect(t.question.id, 'q003');
      expect(t.stage, QuestionStage.open);
    });

    test('答えはじめた次の質問は、前の質問を今日答え終えていても出す', () {
      final data = _data(
        progress: {
          'q001': {'me': DateTime(2024, 5, 1), 'you': DateTime(2024, 5, 1)},
          'q002': {'you': DateTime(2024, 5, 1)},
        },
      );
      final t = todayQuestion(data, _may1)!;
      expect(t.question.id, 'q002');
      expect(t.stage, QuestionStage.partnerAnswered);
    });

    test('全部答え終えたら、答え終えた日だけ答え合わせを出し、そのあとは出さない', () {
      final all = {
        for (final q in questions)
          q.id: {'me': DateTime(2024, 5, 1), 'you': DateTime(2024, 5, 1)},
      };
      final data = _data(progress: all);
      expect(todayQuestion(data, _may1)!.question.id, questions.last.id);
      expect(todayQuestion(data, DateTime(2024, 5, 2)), isNull);
    });

    test('相手がまだ参加していない・解除したあとは出さない', () {
      final alone = Pair(
        id: 'pair',
        members: const ['me'],
        names: const {'me': 'さき'},
        startedOn: DateTime(2024, 4, 1),
        inviteCode: 'ABC234',
      );
      expect(todayQuestion(_data(pair: alone), _may1), isNull);
      expect(
        todayQuestion(
          _data(
            pair: _pair.unpair(by: 'you', at: DateTime(2024, 4, 30)),
          ),
          _may1,
        ),
        isNull,
      );
    });
  });

  test('answeredQuestions: ふたりの答えがそろった質問だけを、答え終えた日の新しい順に', () {
    final data = _data(
      progress: {
        'q001': {'me': DateTime(2024, 4, 1), 'you': DateTime(2024, 4, 1)},
        'q002': {'me': DateTime(2024, 4, 2), 'you': DateTime(2024, 4, 3)},
        // 相手の答えをまだ読めていない
        'q003': {'me': DateTime(2024, 4, 4), 'you': DateTime(2024, 4, 4)},
        // 相手がまだ答えていない
        'q004': {'me': DateTime(2024, 4, 5)},
      },
      answers: [
        _answer('q001', 'me', 'a'),
        _answer('q001', 'you', 'b'),
        _answer('q002', 'me', 'c'),
        _answer('q002', 'you', 'd'),
        _answer('q003', 'me', 'e'),
        _answer('q004', 'me', 'f'),
      ],
    );
    final items = answeredQuestions(data);
    expect([for (final i in items) i.question.id], ['q002', 'q001']);
    expect(items.first.completedOn, DateTime(2024, 4, 3));
    expect(items.first.mine.text, 'c');
    expect(items.first.partner.text, 'd');
  });

  test('質問の一覧: ID は重ならず、どの質問にも日本語と英語の文がある', () {
    final ids = [for (final q in questions) q.id];
    expect(ids.toSet().length, ids.length);
    for (final name in ['app_ja.arb', 'app_en.arb']) {
      final arb = jsonDecode(
        File('lib/l10n/$name').readAsStringSync(),
      ) as Map<String, Object?>;
      final message = arb['question']! as String;
      for (final id in ids) {
        expect(
          RegExp('\\b$id\\{[^}]+\\}').hasMatch(message),
          isTrue,
          reason: '$name に $id の文がない',
        );
      }
    }
  });

  test('Answer と、だれがいつ答えたかは JSON で往復でき、古いデータ (項目なし) は空として読む', () {
    final data = _data(
      progress: {
        'q001': {'me': DateTime(2024, 5, 1), 'you': DateTime(2024, 4, 30)},
      },
      answers: [_answer('q001', 'me', '白浜の海')],
    );
    final back = AppData.fromJson(
      jsonDecode(jsonEncode(data.toJson())) as Map<String, Object?>,
    );
    expect(back.questionProgress, data.questionProgress);
    expect(back.answers.single.toJson(), data.answers.single.toJson());

    final old = AppData.fromJson({'uid': 'me'});
    expect(old.answers, isEmpty);
    expect(old.questionProgress, isEmpty);
    // 日付として読めないものは除く
    expect(questionProgressFromJson({'me': '2024-05-01', 'you': 3}), {
      'me': DateTime(2024, 5, 1),
    });
  });

  test('ペア解除後の書き出しには、自分の答えだけを質問の文といっしょに入れる', () {
    final data = _data(
      answers: [
        _answer('q001', 'me', '白浜の海'),
        _answer('q001', 'you', 'おばあちゃんちの川'),
      ],
    );
    final export = buildOwnPostsExport(
      data,
      _may1,
      questionText: (id) => '質問 $id',
    );
    final answers = export.json['answers']! as List<Object?>;
    expect(answers, [
      {..._answer('q001', 'me', '白浜の海').toJson(), 'question': '質問 q001'},
    ]);
  });
}
