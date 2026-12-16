// 02 ホームに何を出すか (docs/DESIGN.md「02 ホーム: 見た目」)。画面は、ここで決めたものを並べて操作をつなぐだけにする。
// 端末ごとの記録 (閉じた案内) は、呼ぶ側が集合で渡す。文言は画面で作る (ここは言語を知らない)。
import 'anniversary.dart';
import 'models.dart';
import 'partner_news.dart';
import 'planning.dart';
import 'questions.dart';
import 'special_days.dart';

/// 「思い出にする？」を面に出すのは、過ぎてからこの日数まで (それより前のものは、やることの行に出す)。
const justWentDays = 3;

/// 面に出す、おでかけが終わった予定。[justWentDays] 日以内に過ぎて、まだ思い出にしていないもの。なければ null。
Plan? justWentPlan(List<Plan> awaiting, DateTime today) {
  final p = awaiting.firstOrNull;
  if (p == null) return null;
  return daysUntil(dateOnly(today), p.lastDay) <= justWentDays ? p : null;
}

/// 「これから」「今日」のカードの 1 行。
sealed class HomeUpcoming {
  const HomeUpcoming(this.date);
  final DateTime date;
}

/// 何日も続く予定で始まっているものは、今日の行に出す (日付を今日にする)。
final class UpcomingPlan extends HomeUpcoming {
  UpcomingPlan(this.plan, DateTime today)
    : super(plan.covers(today) ? dateOnly(today) : plan.date);
  final Plan plan;
}

final class UpcomingAnniversary extends HomeUpcoming {
  UpcomingAnniversary(this.anniversary) : super(anniversary.date);
  final Anniversary anniversary;
}

final class UpcomingSpecialDay extends HomeUpcoming {
  const UpcomingSpecialDay(this.day, DateTime date) : super(date);
  final SpecialDay day;
}

/// ホームに出すもの。
class HomeView {
  const HomeView({
    required this.next,
    required this.justWent,
    required this.nextIsToday,
    required this.today,
    required this.later,
    required this.makeMemory,
    required this.addPhotos,
    required this.showBirthdayPrompt,
    required this.news,
    required this.lookBack,
    required this.ofTheDay,
    required this.question,
    required this.askMe,
    required this.hasAnswered,
  });

  /// 次のおでかけ (今日を含む)。
  final Plan? next;

  /// 面に出す、おでかけが終わった直後の予定 (「思い出にする」)。
  final Plan? justWent;

  /// 次のおでかけが今日か (今日のカードを面の下に置く)。
  final bool nextIsToday;

  /// 今日のもの (面に出した予定を除く)。
  final List<HomeUpcoming> today;

  /// これから: 面に出した予定のほかの予定 (近い順に 3 つまで) と、1 か月以内の記念日・誕生日。日付の順。
  final List<HomeUpcoming> later;

  /// やること: 思い出にする? (面に出したものを除き、3 つまで)。
  final List<Plan> makeMemory;

  /// やること: 相手が残した思い出に、自分の写真も足す? (1 つまで)。
  final Memory? addPhotos;

  /// やること: 自分の誕生日の登録。
  final bool showBirthdayPrompt;

  /// 相手の新着。
  final List<NewsItem> news;

  /// あの日のこと (◯か月前・◯年前の今日)。
  final List<({Memory memory, LookBack ago})> lookBack;

  /// 懐かしむ思い出がない日の、前の思い出から 1 つ。
  final Memory? ofTheDay;

  /// 今日の質問。
  final TodayQuestion? question;

  /// 自分がまだ答えていない (答える番がある) か。
  final bool askMe;

  /// これまでに答えた質問があるか (「これまでの質問」を出す)。
  final bool hasAnswered;
}

/// ホームに出すものを決める。[skipped] は「行かなかった」を押した予定、[photosDismissed] は「写真も足す?」を閉じた思い出、
/// [birthdayPromptDismissed] は誕生日の登録の案内を閉じたか。
HomeView homeView(
  AppData data,
  DateTime today, {
  required Set<String> skipped,
  required Set<String> photosDismissed,
  required bool birthdayPromptDismissed,
}) {
  final pair = data.pair;
  // 面に出すのは、ふたりの予定 (おでかけ) だけ。個人の予定は「今後の予定」の行に出す
  final next = nextPlan(outings(data.plans), today);
  final awaiting = plansAwaitingMemory(
    data.plans,
    data.memories,
    today,
    skipped: skipped,
  );
  // おでかけの直後 (3 日以内) は、面に「思い出にする」を出す。ほかはやることの行に
  final nextIsToday = next != null && next.covers(today);
  final justWent = nextIsToday ? null : justWentPlan(awaiting, today);
  final heroPlanId = justWent == null ? next?.id : null;
  final laterPlans =
      data.plans
          .where((p) => !p.endedBefore(today) && p.id != heroPlanId)
          .toList()
        ..sort(comparePlans);
  final upcoming = <HomeUpcoming>[
    for (final p in [
      ...laterPlans.where((p) => p.covers(today)),
      ...laterPlans.where((p) => daysUntil(p.date, today) > 0).take(3),
    ])
      UpcomingPlan(p, today),
  ];
  final startedOn = pair?.startedOn;
  final anniversary = startedOn == null
      ? null
      : nextAnniversary(startedOn, today);
  if (anniversary != null && daysUntil(anniversary.date, today) <= 30) {
    upcoming.add(UpcomingAnniversary(anniversary));
  }
  final special = nextSpecialDay(data.specialDays, today);
  if (special != null && daysUntil(special.date, today) <= 30) {
    upcoming.add(UpcomingSpecialDay(special.day, special.date));
  }
  upcoming.sort((a, b) => a.date.compareTo(b.date));

  final lookBack = lookBackMemories(data.memories, today);
  final question = todayQuestion(data, today);
  return HomeView(
    next: next,
    justWent: justWent,
    nextIsToday: nextIsToday,
    today: [
      for (final u in upcoming)
        if (daysUntil(u.date, today) == 0) u,
    ],
    later: [
      for (final u in upcoming)
        if (daysUntil(u.date, today) > 0) u,
    ],
    makeMemory: awaiting.where((p) => p != justWent).take(3).toList(),
    addPhotos: partnerMemoriesForPhotos(
      data.memories,
      data.uid,
      today,
      dismissed: photosDismissed,
    ).firstOrNull,
    showBirthdayPrompt:
        !birthdayPromptDismissed &&
        !data.specialDays.any(
          (d) => d.kind == SpecialDayKind.birthday && d.createdBy == data.uid,
        ),
    news: partnerNews(data, today),
    lookBack: lookBack,
    ofTheDay: lookBack.isEmpty ? memoryOfTheDay(data.memories, today) : null,
    question: question,
    askMe:
        question?.stage == QuestionStage.open ||
        question?.stage == QuestionStage.partnerAnswered,
    hasAnswered: answeredQuestions(data).isNotEmpty,
  );
}
