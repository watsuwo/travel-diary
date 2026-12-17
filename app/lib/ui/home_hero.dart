// 02 ホームのいちばん上 (次のおでかけの切符) と、今日の質問・これからの節 (docs/DESIGN.md「02 ホーム: 見た目」)。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/anniversary.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import '../domain/questions.dart';
import '../state/app_controller.dart';
import '../state/home_navigation.dart';
import '../state/place_visits.dart';
import 'format.dart';
import 'confirm.dart';
import 'icon_tile.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'plan_detail_screen.dart';
import 'question_screen.dart';
import 'section_heading.dart';
import 'theme.dart';
import 'ticket.dart';

/// 予定がないときの候補にする行きたい場所。これからの予定がなく、まだ行っていない場所を、新しく保存した順に。
/// [day] (候補の空いている日) があれば、その日が会期の外のイベントは出さない (2026-12-16。前は会期を見ずに
/// 「この日行く」で予定を入れ、相手にも通知していた。場所の詳細から選ぶ日は、もとから会期の中だけ)。
List<Place> suggestionPlaces(
  AppData data,
  Map<String, PlaceVisit> visits, {
  DateTime? day,
}) => rankPlaces(
  data.places.where((p) {
    final v = visits[p.id] ?? PlaceVisit.none;
    return v.upcoming == null &&
        v.lastVisit == null &&
        (day == null || p.openOn(day));
  }),
);

/// ホームのいちばん上。おでかけの状態で、主役を 1 つにする:
/// 終わった直後は予定の面に「思い出にする」、予定があれば次のおでかけの切符 (半券にあと何日)、
/// なければ空いている週末と行きたい場所 1 つ (まだ切符ではないので、細い線の面にのせる)。
class HomeHero extends ConsumerStatefulWidget {
  const HomeHero({
    super.key,
    required this.next,
    required this.justWent,
    this.dateInHeader = false,
    this.suggestionInHeader = false,
  });
  final bool dateInHeader;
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

  /// 場所の名前 (切符の中で大きく)。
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
          TicketLabel(l.homeJustWentHeading(formatPlanDates(l, plan))),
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
                    .read(appControllerProvider.notifier)
                    .setPlanSkipped(plan.id),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// A. 予定がある: 次のおでかけの切符。左に札・場所・日付、右の半券にあと何日。押すと予定の詳細 (道順・場所・思い出にする)。
  Widget _planned(BuildContext context, Plan p) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final today = ref.watch(clockProvider)();
    return TicketFace(
      key: const Key('home.nextPlan'),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PlanDetailScreen(planId: p.id)),
      ),
      // 読み上げは「場所、5月4日(土)・あと3日、10:00開始」とまとめて読む
      semanticLabel: [
        p.title,
        if (p.multiDay)
          l.dateWithRelative(
            formatPlanDates(l, p),
            formatRelative(l, p.covers(today) ? today : p.date, today),
          )
        else
          formatDateWithRelative(l, p.date, today),
        if (p.startTime case final time?) l.ticketStartsAt(time),
      ].join('、'),
      stubWidth: 96,
      stub: ExcludeSemantics(child: TicketCountdown(planDaysUntil(p, today))),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TicketLabel(l.homeNextPlanHeading),
            const SizedBox(height: 12),
            Text(
              p.title,
              style: _big(context),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (!widget.dateInHeader || p.startTime != null)
              const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                if (!widget.dateInHeader)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: TicketDate(p.date),
                  ),
                // 何日も続く予定は「12月29日(火)まで」を添える
                if (p.multiDay)
                  Text(
                    l.planUntil(formatDate(l, p.lastDay)),
                    key: const Key('home.nextPlan.period'),
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                if (p.startTime case final time?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 1),
                    child: Text(
                      time,
                      style: AppTheme.numerals(
                        22,
                        color: scheme.onSurfaceVariant,
                        weight: FontWeight.w500,
                        height: 1,
                      ),
                    ),
                  ),
              ],
            ),
          ],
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
    final busy = {for (final p in data.plans) ...p.days};
    final day = suggestDates(today, busy, count: 1).firstOrNull;
    final places = suggestionPlaces(data, watchPlaceVisits(ref), day: day);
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

    // 予定がないときも、まだ行き先の入っていない切符の形で出す。半券は、空いている日まであと何日 (薄い色)
    return TicketFace(
      key: const Key('home.suggest'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      stubWidth: 84,
      stub: day == null
          ? null
          : ExcludeSemantics(
              child: TicketCountdown(
                daysUntil(day, today),
                size: 44,
                color: scheme.onSurfaceVariant,
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!widget.suggestionInHeader) ...[
            TicketLabel(l.homeSuggestHeading),
            const SizedBox(height: 10),
          ],
          if (day != null)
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
            // 切符の中は高さを中身から決める (IntrinsicHeight) ので、ListTile ではなく行で組む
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
/// [note] は名前の下に灰色で出す一言 (何日も続く予定の「12月29日(火)まで」)。
/// [planId] は予定の ID。押すと予定の詳細を開く。記念日・誕生日は null で、押すとカレンダーのその日。
/// [icon] は頭のアイコン (予定は行き先のタグ、記念日は旗、誕生日はケーキ。カレンダーの一覧と同じ)。
/// [special] は記念日・誕生日 (アイコンの地をローズにする)。
typedef UpcomingItem = ({
  Key key,
  String title,
  DateTime date,
  String? kind,
  String? note,
  String? planId,
  IconData icon,
  bool special,

  /// 個人の予定 (頭のアイコンを灰色に)。
  bool personal,
});

/// 今後の予定: 面に出した予定のほかの予定と、1 か月以内の記念日・誕生日を、日付の順に地の上に並べる。
/// 行は左に日付 (12.19 と曜日)、真ん中に名前 (記念日は下に「記念日」)、右にあと何日。行のあいだは細い線。
/// 予定の行は押すと予定の詳細、記念日・誕生日の行はカレンダーのその日。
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
            onTap: () => switch (it.planId) {
              final id? => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PlanDetailScreen(planId: id),
                ),
              ),
              null => ref.read(homeRequestProvider.notifier).showDay(it.date),
            },
            // 読み上げは「名前、5月14日(火)・あと13日」とまとめて読む
            child: Semantics(
              label: [
                it.title,
                formatDateWithRelative(l, it.date, today),
                ?it.note,
              ].join('、'),
              excludeSemantics: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      ListDate(it.date),
                      const SizedBox(width: 10),
                      // 頭のアイコン (カレンダーの一覧と同じ形)。種類が形と色で分かる
                      IconTile(
                        icon: it.icon,
                        special: it.special,
                        muted: it.personal,
                      ),
                      const SizedBox(width: 10),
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
                            if (it.note case final note?)
                              Text(
                                note,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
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
