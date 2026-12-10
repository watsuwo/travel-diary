// 02 ホームのいちばん上 (次のおでかけ) と、今日の質問・これからの節 (docs/DESIGN.md「02 ホーム: 見た目」)。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/hint_store.dart';
import '../domain/anniversary.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import '../domain/questions.dart';
import '../state/app_controller.dart';
import '../state/home_navigation.dart';
import '../state/place_visits.dart';
import 'format.dart';
import 'confirm.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'question_screen.dart';
import 'section_heading.dart';
import 'theme.dart';
import 'ticket.dart';

/// 予定がないときの候補にする行きたい場所。これからの予定がなく、まだ行っていない場所を、新しく保存した順に。
List<Place> suggestionPlaces(AppData data, Map<String, PlaceVisit> visits) =>
    rankPlaces(
      data.places.where((p) {
        final v = visits[p.id] ?? PlaceVisit.none;
        return v.upcoming == null && v.lastVisit == null;
      }),
    );

/// ホームのいちばん上。おでかけの状態で、主役を 1 つにする:
/// 終わった直後は予定の面に「思い出にする」、予定があれば次のおでかけと残り日数、
/// なければ空いている週末と行きたい場所 1 つ。
class HomeHero extends ConsumerStatefulWidget {
  const HomeHero({
    super.key,
    required this.next,
    required this.justWent,
    this.inHeader = false,
    this.suggestionInHeader = false,
  });
  final bool inHeader;
  final bool suggestionInHeader;

  final Plan? next;
  final Plan? justWent;

  @override
  ConsumerState<HomeHero> createState() => _HomeHeroState();
}

class _HomeHeroState extends ConsumerState<HomeHero> {
  /// 「ほかの場所」で何番目の候補を見ているか。
  var _candidate = 0;

  @override
  Widget build(BuildContext context) {
    final justWent = widget.justWent;
    final next = widget.next;
    return KeyedSubtree(
      key: const Key('home.hero'),
      child: justWent != null
          ? _justWent(context, justWent)
          : next != null
          ? _planned(context, next)
          : _suggest(context),
    );
  }

  /// 場所の名前。
  TextStyle? _big(BuildContext context) =>
      Theme.of(context).textTheme.headlineSmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 1.3,
      );

  /// 進める操作 (ミントの塗り)。
  Widget _button({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) => FilledButton.icon(
    key: key,
    style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
    icon: Icon(icon),
    label: Text(label),
    onPressed: onPressed,
  );

  /// ほかの操作 (文字だけ。補足の色)。
  Widget _textButton({
    required Key key,
    required String label,
    required VoidCallback onPressed,
  }) => TextButton(
    key: key,
    style: TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
      minimumSize: const Size(0, 48),
    ),
    onPressed: onPressed,
    child: Text(label),
  );

  /// C. おでかけが終わった: 予定の面に、思い出にする。
  Widget _justWent(BuildContext context, Plan plan) {
    final l = context.l10n;
    return TicketFace(
      key: const Key('home.justWent'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TicketLabel(l.homeJustWentHeading(formatDate(l, plan.date))),
          const SizedBox(height: 12),
          Text(
            plan.title,
            style: _big(context),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _button(
                key: Key('home.makeMemory.${plan.id}'),
                icon: Icons.add_a_photo_outlined,
                label: l.calendarMakeMemoryTooltip,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MakeMemoryScreen(fromPlan: plan),
                  ),
                ),
              ),
              _textButton(
                key: Key('home.skipMemory.${plan.id}'),
                label: l.homeMakeMemorySkip,
                onPressed: () => ref
                    .read(dismissedHintsProvider.notifier)
                    .dismiss(skipMemoryHint(plan.id)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 行き先、残り日数、日時をまとめて押せるようにする。
  Widget _planned(BuildContext context, Plan p) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final today = ref.watch(clockProvider)();
    final days = daysUntil(p.date, today);
    final header = widget.inHeader;
    final ink = header ? Colors.white : scheme.onSurface;
    void open() => ref.read(homeRequestProvider.notifier).showDay(p.date);
    return Semantics(
      key: const Key('home.nextPlan'),
      label: [
        p.title,
        formatDateWithRelative(l, p.date, today),
        if (p.startTime case final time?) l.ticketStartsAt(time),
      ].join('、'),
      button: true,
      excludeSemantics: true,
      onTap: open,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: open,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          child: Padding(
            padding: EdgeInsets.only(
              top: header ? 0 : 8,
              bottom: header ? 4 : 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 14,
                  children: [
                    Text(
                      l.homeNextPlanHeading,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: header ? AppTheme.mint : scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      days == 0
                          ? l.relativeToday
                          : days == 1
                          ? l.relativeTomorrow
                          : l.relativeInDays(days),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: header ? AppTheme.pink : scheme.tertiary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        p.title,
                        style: _big(context)?.copyWith(
                          color: ink,
                          fontSize: header ? 32 : 26,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(Icons.chevron_right, color: ink),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TicketDate(p.date, size: 22, highlight: header),
                      if (p.startTime case final time?)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.schedule_outlined, size: 18, color: ink),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                time,
                                style: AppTheme.numerals(23, color: ink),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// B. 予定がない: いちばん近い空いている週末と、行きたい場所 1 つ。
  Widget _suggest(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    final busy = {for (final p in data.plans) p.date, ...data.busyDays};
    final day = suggestDates(today, busy, count: 1).firstOrNull;
    final places = suggestionPlaces(data, watchPlaceVisits(ref));
    final place = places.isEmpty ? null : places[_candidate % places.length];

    Future<void> schedule(Place place, DateTime day) async {
      final messenger = ScaffoldMessenger.of(context);
      final controller = ref.read(appControllerProvider.notifier);
      final plan = await controller.addPlan(
        title: place.name,
        date: day,
        fromPlace: place,
      );
      // 前の知らせは閉じて、最後の 1 つだけ出す (date_pick_screen.dart と同じ)
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l.homeSuggestAdded(formatDate(l, day))),
            action: SnackBarAction(
              key: const Key('home.suggest.undo'),
              label: l.commonUndo,
              onPressed: () => controller.deletePlan(plan.id),
            ),
          ),
        );
    }

    return TicketFace(
      key: const Key('home.suggest'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!widget.suggestionInHeader) ...[
            TicketLabel(l.homeSuggestHeading),
            const SizedBox(height: 10),
          ],
          if (day != null)
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  // 「11月28日(土)は / 予定なし」の位置でだけ折る
                  keepLastPhrase(
                    l.homeSuggestFreeDay(formatDate(l, day)),
                    marks: const ['は'],
                  ),
                  key: const Key('home.suggest.day'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                DaysLeft(daysUntil(day, today)),
              ],
            ),
          const SizedBox(height: 10),
          if (place == null) ...[
            Text(
              l.homeSuggestNoPlaces,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('home.suggest.openPlaces'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              icon: const Icon(Icons.favorite_border),
              label: Text(l.homeSuggestOpenPlaces),
              onPressed: () => ref
                  .read(homeRequestProvider.notifier)
                  .selectTab(HomeTabs.places),
            ),
            const SizedBox(height: 6),
          ] else ...[
            // 候補の場所。アイコンは丸の面にのせず、上下を細い線で区切る
            const Divider(height: 1),
            Padding(
              key: Key('home.suggest.place.${place.id}'),
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Icon(placeTagIcon(place.tag), color: scheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          place.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (place.addedBy != data.uid)
                          Text(
                            l.placeSavedBy(
                              data.pair?.names[place.addedBy] ??
                                  l.placePartnerFallback,
                            ),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (day != null)
                  _button(
                    key: const Key('home.suggest.schedule'),
                    icon: Icons.event_available,
                    label: l.placeSchedule,
                    onPressed: () => schedule(place, day),
                  ),
                if (places.length > 1)
                  _textButton(
                    key: const Key('home.suggest.another'),
                    label: l.homeSuggestAnother,
                    onPressed: () => setState(() => _candidate++),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// まだ答えていない今日の質問。カードにのせず、上に区切りの線を引いた地の上の節にする。
/// 問いを大きく太く、「答える」は右に青緑の線のボタン。やることの行には混ぜない。
class TodayQuestionCard extends StatelessWidget {
  const TodayQuestionCard({
    super.key,
    required this.today,
    required this.partnerName,
  });

  final TodayQuestion today;
  final String partnerName;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return QuestionSection(
      key: const Key('home.question'),
      label: l.questionTodayTitle,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l.question(today.question.id),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(width: 12),
            AnswerQuestionButton(question: today.question),
          ],
        ),
        if (today.stage == QuestionStage.partnerAnswered) ...[
          const SizedBox(height: 4),
          Text(
            l.questionPartnerAnswered(partnerName),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// 今後の予定の 1 つ (予定・記念日・誕生日)。
/// [kind] は記念日・誕生日の種類 (「記念日」「誕生日」)。名前の下にローズの太字で出す (カレンダーの一覧と同じ)。予定は null。
typedef UpcomingItem = ({Key key, String title, DateTime date, String? kind});

/// 今後の予定: 面に出した予定のほかの予定と、1 か月以内の記念日・誕生日を、日付の順に地の上に並べる。
/// 行は左に日付 (12.19 と曜日)、真ん中に名前 (記念日は下に「記念日」)、右にあと何日。行のあいだは細い線。押すとカレンダーのその日。
class UpcomingCard extends ConsumerWidget {
  const UpcomingCard({
    super.key,
    required this.title,
    required this.items,
    this.countdown = true,
  });

  final String title;

  final List<UpcomingItem> items;

  /// 右にあと何日を出す (「今日」の節では、どの行も今日なので出さない)。
  final bool countdown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (items.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    final theme = Theme.of(context);
    final today = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(title, padding: const EdgeInsets.fromLTRB(0, 24, 0, 4)),
        for (final it in items) ...[
          InkWell(
            key: it.key,
            onTap: () =>
                ref.read(homeRequestProvider.notifier).showDay(it.date),
            // 読み上げは「名前、5月14日(火)・あと13日」とまとめて読む
            child: Semantics(
              label: '${it.title}、${formatDateWithRelative(l, it.date, today)}',
              excludeSemantics: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      ListDate(it.date),
                      const SizedBox(width: 14),
                      // 記念日・誕生日は、名前の下にローズの太字で種類を出して予定と見分ける (カレンダーの一覧と同じ)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              it.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                height: 1.4,
                              ),
                            ),
                            if (it.kind case final kind?)
                              Text(
                                kind,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.tertiary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (countdown) ...[
                        const SizedBox(width: 8),
                        DaysLeft(daysUntil(it.date, today)),
                      ],
                      // 押すとカレンダーのその日へ行けることを示す
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Divider(height: 1),
        ],
      ],
    );
  }
}
