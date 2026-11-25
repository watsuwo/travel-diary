// 答え合わせの質問 (docs/DESIGN.md「答え合わせの質問」)。
// アプリが 1 日に 1 問まで質問を出し、ふたりとも答えたら相手の答えが見られる。
// 次の質問は、ふたりが答え終えた翌日に出す (答えていない質問がたまらないように)。
import 'models.dart';

/// 質問。文は端末の言語に合わせて画面の側で作る (app_*.arb の question)。
class Question {
  const Question(this.id, {this.place = false});

  /// 保存データに書く ID。変えない。
  final String id;

  /// 答えに場所が出てくる質問。相手の答えを「行きたい」に入れられるようにする。
  final bool place;
}

/// 質問の一覧。この順に出す。
/// **末尾に足すだけにする** (途中に入れたり消したりすると、出ている版のアプリと出す順番がずれる)。
/// 足したら app_ja.arb と app_en.arb の question にも文を足す。
const questions = <Question>[
  Question('q001', place: true),
  Question('q002'),
  Question('q003', place: true),
  Question('q004'),
  Question('q005', place: true),
  Question('q006', place: true),
  Question('q007'),
  Question('q008'),
  Question('q009', place: true),
  Question('q010'),
  Question('q011'),
  Question('q012', place: true),
  Question('q013', place: true),
  Question('q014'),
  Question('q015'),
  Question('q016'),
  Question('q017', place: true),
  Question('q018', place: true),
  Question('q019'),
  Question('q020', place: true),
  Question('q021'),
  Question('q022', place: true),
  Question('q023', place: true),
  Question('q024'),
  Question('q025', place: true),
  Question('q026'),
  Question('q027'),
  Question('q028', place: true),
  Question('q029'),
  Question('q030', place: true),
];

/// 答え合わせの文書の ID。1 つの質問に 1 人 1 つ。
String answerDocId(String questionId, String uid) => '${questionId}_$uid';

/// 今日のカードの状態。
enum QuestionStage {
  /// まだふたりとも答えていない。
  open,

  /// 相手はもう答えた (自分が答えると見られる)。
  partnerAnswered,

  /// 自分は答えた。相手を待っている。
  waitingPartner,

  /// 今日ふたりとも答え終えた (答え合わせ)。次の質問は明日。
  revealed,
}

class TodayQuestion {
  const TodayQuestion(this.question, this.stage);

  final Question question;
  final QuestionStage stage;
}

/// ふたりが答え終えた日 (2 人の答えた日のうち遅いほう)。まだなら null。
DateTime? _completedOn(Map<String, DateTime>? answered, String a, String b) {
  final x = answered?[a], y = answered?[b];
  if (x == null || y == null) return null;
  return x.isAfter(y) ? x : y;
}

/// 今日ホームに出す質問。出さないとき (相手が未参加・解除した・全部答え終えた) は null。
///
/// 一覧の順に、ふたりとも答えていない最初の質問を出す。ただし、ひとつ前の質問を
/// ふたりが答え終えた日が今日なら、次の質問は出さずに、その答え合わせを出す。
TodayQuestion? todayQuestion(AppData data, DateTime today) {
  final pair = data.pair;
  if (pair == null || !pair.isComplete || pair.isUnpaired) return null;
  final me = data.uid;
  final partner = pair.partnerOf(me)!;
  final t = dateOnly(today);

  TodayQuestion? revealedToday(Question? q, DateTime? on) =>
      q != null && on != null && !on.isBefore(t)
      ? TodayQuestion(q, QuestionStage.revealed)
      : null;

  Question? lastDone;
  DateTime? lastDoneOn;
  for (final q in questions) {
    final answered = data.questionProgress[q.id];
    final on = _completedOn(answered, me, partner);
    if (on != null) {
      lastDone = q;
      lastDoneOn = on;
      continue;
    }
    final stage = answered?.containsKey(me) ?? false
        ? QuestionStage.waitingPartner
        : answered?.containsKey(partner) ?? false
        ? QuestionStage.partnerAnswered
        : QuestionStage.open;
    // 答えはじめた質問は、前の質問を今日答え終えていても出す (答えたものが見えなくならないように)
    if (stage != QuestionStage.open) return TodayQuestion(q, stage);
    return revealedToday(lastDone, lastDoneOn) ?? TodayQuestion(q, stage);
  }
  return revealedToday(lastDone, lastDoneOn);
}

/// その質問への、その人の答え。手元にない (まだ答えていない・相手の答えをまだ読めていない) なら null。
Answer? answerOf(AppData data, String questionId, String uid) {
  for (final a in data.answers) {
    if (a.questionId == questionId && a.uid == uid) return a;
  }
  return null;
}

/// 答え合わせが済んだ質問。
class AnsweredQuestion {
  const AnsweredQuestion({
    required this.question,
    required this.completedOn,
    required this.mine,
    required this.partner,
  });

  final Question question;
  final DateTime completedOn;
  final Answer mine;
  final Answer partner;
}

/// ふたりとも答えた質問を、答え終えた日の新しい順に (同じ日なら後ろの質問を先に)。
/// 相手の答えをまだ読めていない質問は入れない。
List<AnsweredQuestion> answeredQuestions(AppData data) {
  final pair = data.pair;
  final partner = pair?.partnerOf(data.uid);
  if (partner == null) return const [];
  final out = <(int, AnsweredQuestion)>[];
  for (final (i, q) in questions.indexed) {
    final on = _completedOn(data.questionProgress[q.id], data.uid, partner);
    final mine = answerOf(data, q.id, data.uid);
    final theirs = answerOf(data, q.id, partner);
    if (on == null || mine == null || theirs == null) continue;
    out.add((
      i,
      AnsweredQuestion(
        question: q,
        completedOn: on,
        mine: mine,
        partner: theirs,
      ),
    ));
  }
  out.sort((a, b) {
    final byDate = b.$2.completedOn.compareTo(a.$2.completedOn);
    return byDate != 0 ? byDate : b.$1.compareTo(a.$1);
  });
  return [for (final (_, a) in out) a];
}
