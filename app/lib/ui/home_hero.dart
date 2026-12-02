// 02 ホームのいちばん上の面と、今日の質問・これからのカード (docs/DESIGN.md「02 ホーム: 見た目」)。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/hint_store.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import '../domain/questions.dart';
import '../state/app_controller.dart';
import '../state/skipped_plans.dart';
import 'format.dart';
import 'home_shell.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'question_screen.dart';
import 'section_heading.dart';

/// 「思い出にする？」を面に出すのは、過ぎてからこの日数まで (それより前のものは、やることの行に出す)。
const justWentDays = 3;

/// 面に出す、おでかけが終わった予定。3 日以内に過ぎて、まだ思い出にしていないもの。なければ null。
Plan? justWentPlan(List<Plan> awaiting, DateTime today) {
  final p = awaiting.firstOrNull;
  if (p == null) return null;
  return dateOnly(today).difference(p.date).inDays <= justWentDays ? p : null;
}

/// 予定がないときの候補にする行きたい場所。これからの予定がなく、まだ行っていない場所を、新しく保存した順に。
List<Place> suggestionPlaces(
  AppData data,
  DateTime today, {
  required Set<String> skipped,
}) => rankPlaces(
  data.places.where(
    (p) =>
        upcomingPlanAt(data.plans, p.id, today) == null &&
        lastVisitAt(data.plans, data.memories, p.id, today, skipped: skipped) ==
            null,
  ),
);

/// ホームのいちばん上の面 (テラコッタ)。おでかけの状態で、主役を 1 つにする:
/// 終わった直後は「思い出にする」、予定があれば次のおでかけ、なければ空いている週末と行きたい場所 1 つ。
class HomeHero extends ConsumerStatefulWidget {
  const HomeHero({super.key, required this.next, required this.justWent});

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
    final scheme = Theme.of(context).colorScheme;
    final justWent = widget.justWent;
    final next = widget.next;
    return Material(
      key: const Key('home.hero'),
      color: scheme.primaryContainer,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: justWent != null
          ? _justWent(context, justWent)
          : next != null
          ? _planned(context, next)
          : _suggest(context),
    );
  }

  TextStyle? _heading(BuildContext context) => Theme.of(context)
      .textTheme
      .titleSmall
      ?.copyWith(
        color: Theme.of(context).colorScheme.onPrimaryContainer
            .withValues(alpha: 0.85),
      );

  TextStyle? _big(BuildContext context) =>
      Theme.of(context).textTheme.headlineMedium?.copyWith(
        color: Theme.of(context).colorScheme.onPrimaryContainer,
        fontWeight: FontWeight.w700,
        height: 1.25,
      );

  /// 面の中の塗りのボタン (地がテラコッタなので、生成りで塗る)。
  Widget _button(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return FilledButton.icon(
      key: key,
      style: FilledButton.styleFrom(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.primary,
        minimumSize: const Size(0, 48),
      ),
      icon: Icon(icon),
      label: Text(label),
      onPressed: onPressed,
    );
  }

  Widget _textButton({
    required Key key,
    required String label,
    required VoidCallback onPressed,
  }) => TextButton(
    key: key,
    style: TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
    ),
    onPressed: onPressed,
    child: Text(label),
  );

  /// C. おでかけが終わった: 思い出にする。
  Widget _justWent(BuildContext context, Plan plan) {
    final l = context.l10n;
    return Padding(
      key: const Key('home.justWent'),
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.homeJustWentHeading(formatDate(l, plan.date)),
            style: _heading(context),
          ),
          const SizedBox(height: 6),
          Text(
            plan.title,
            style: _big(context),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _button(
                context,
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

  /// A. 予定がある: 次のおでかけ。押すとカレンダーのその日。
  Widget _planned(BuildContext context, Plan p) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final on = scheme.onPrimaryContainer;
    final today = ref.watch(clockProvider)();
    return InkWell(
      key: const Key('home.nextPlan'),
      onTap: () => context
          .findAncestorStateOfType<HomeShellState>()
          ?.showOnCalendar(p.date),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
        child: Row(
          children: [
            Expanded(
              // 読み上げは「場所、5月4日(土)・あと3日」とまとめて読む
              child: Semantics(
                label: '${p.title}、${formatDateWithRelative(l, p.date, today)}',
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.homeNextPlanHeading, style: _heading(context)),
                    const SizedBox(height: 6),
                    Text(
                      p.title,
                      style: _big(context),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          [formatDate(l, p.date), ?p.startTime].join(' '),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: on,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.tertiary,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            formatRelative(l, p.date, today),
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: scheme.onTertiary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Icon(Icons.chevron_right, color: on.withValues(alpha: 0.85)),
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
    final on = scheme.onPrimaryContainer;
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    final busy = {for (final p in data.plans) p.date, ...data.busyDays};
    final day = suggestDates(today, busy, count: 1).firstOrNull;
    final places = suggestionPlaces(
      data,
      today,
      skipped: ref.watch(skippedPlanIdsProvider),
    );
    final place = places.isEmpty ? null : places[_candidate % places.length];
    final shell = context.findAncestorStateOfType<HomeShellState>();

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

    return Padding(
      key: const Key('home.suggest'),
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.homeSuggestHeading, style: _heading(context)),
          const SizedBox(height: 6),
          if (day != null)
            Text(
              l.homeSuggestFreeDay(formatDate(l, day)),
              key: const Key('home.suggest.day'),
              style: theme.textTheme.titleLarge?.copyWith(
                color: on,
                fontWeight: FontWeight.w700,
              ),
            ),
          const SizedBox(height: 12),
          if (place == null) ...[
            Text(
              l.homeSuggestNoPlaces,
              style: theme.textTheme.bodyMedium?.copyWith(color: on),
            ),
            const SizedBox(height: 8),
            _button(
              context,
              key: const Key('home.suggest.openPlaces'),
              icon: Icons.favorite_border,
              label: l.homeSuggestOpenPlaces,
              onPressed: () => shell?.select(2),
            ),
          ] else ...[
            // 候補の場所。押すと場所の詳細 (行きたいのタブ)
            Material(
              color: scheme.surface.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
              child: ListTile(
                key: Key('home.suggest.place.${place.id}'),
                leading: CircleAvatar(
                  backgroundColor: scheme.surface,
                  child: Icon(placeTagIcon(place.tag), color: scheme.primary),
                ),
                title: Text(
                  place.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: on,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: place.addedBy == data.uid
                    ? null
                    : Text(
                        l.placeSavedBy(
                          data.pair?.names[place.addedBy] ??
                              l.placePartnerFallback,
                        ),
                        style: TextStyle(color: on.withValues(alpha: 0.85)),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (day != null)
                  _button(
                    context,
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

/// まだ答えていない今日の質問。やることの行には混ぜず、白いカードで目立たせる。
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
    void answer() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AnswerScreen(question: today.question),
      ),
    );
    return Card(
      key: const Key('home.question'),
      margin: const EdgeInsets.only(top: 12),
      child: InkWell(
        onTap: answer,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.chat_bubble_outline,
                    size: 18,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l.questionTodayTitle,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l.question(today.question.id),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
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
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('question.answer'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: answer,
                child: Text(l.questionAnswer),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// これからの 1 つ (予定・記念日・誕生日)。
typedef UpcomingItem = ({
  Key key,
  IconData icon,
  bool special,
  String title,
  DateTime date,
});

/// これから: 面に出した予定のほかの予定と、1 か月以内の記念日・誕生日を、日付の順に 1 枚のカードで並べる。
class UpcomingCard extends ConsumerWidget {
  const UpcomingCard({super.key, required this.title, required this.items});

  final String title;

  final List<UpcomingItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (items.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final today = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(title),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, it) in items.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 72),
                ListTile(
                  key: it.key,
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: it.special
                        ? scheme.tertiary.withValues(alpha: 0.28)
                        : scheme.primary.withValues(alpha: 0.16),
                    child: Icon(
                      it.icon,
                      size: 20,
                      color: it.special ? scheme.onSurface : scheme.primary,
                    ),
                  ),
                  title: Text(it.title),
                  subtitle: Text(formatDateWithRelative(l, it.date, today)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context
                      .findAncestorStateOfType<HomeShellState>()
                      ?.showOnCalendar(it.date),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
