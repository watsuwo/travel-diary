import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/hint_store.dart';
import '../domain/weekend.dart';
import '../state/app_controller.dart';
import '../state/weekend_controller.dart';
import 'format.dart';
import 'l10n.dart';
import 'ticket.dart';
import 'weekend_actions.dart';
import 'weekend_screen.dart';
import 'weekend_settings_screen.dart';

/// ホームの週末の案のカード (docs/DESIGN.md の「02 ホームのカード」)。次のおでかけのすぐ下に置く。
/// ① まだ設定していない ② 今週末の案がある ③ 相手だけが好きな過ごし方を選んだ (② の下に 1 行)。
/// 案がない週は出さない (「出せませんでした」とも言わない)。
class WeekendHomeCard extends ConsumerWidget {
  const WeekendHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(weekendProvider).value;
    if (state == null) return const SizedBox.shrink();
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    ref.watch(dismissedHintsProvider); // 閉じたらすぐ消す
    final card = weekendCardFor(
      state: state,
      data: data,
      today: today,
      introSnoozed: ref
          .read(dismissedHintsProvider.notifier)
          .isSnoozed(weekendIntroHint, today),
    );
    return switch (card) {
      null => const SizedBox.shrink(),
      WeekendCard.intro => const _IntroCard(),
      WeekendCard.suggestion => _SuggestionCard(
        suggestion: state.suggestion!,
        askGenres: false,
      ),
      WeekendCard.suggestionAskGenres => _SuggestionCard(
        suggestion: state.suggestion!,
        askGenres: true,
      ),
    };
  }
}

void _openSettings(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const WeekendSettingsScreen()));

/// ホームの週末の案の節。カードにのせず、上に区切りの線を引いた地の上に置く (今日の質問と同じ形)。
class _Section extends StatelessWidget {
  const _Section({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [const Divider(height: 1), ...children],
    ),
  );
}

/// 節の小さな見出し (「今週末の案」)。
Widget _label(BuildContext context, String text) {
  final theme = Theme.of(context);
  return Semantics(
    header: true,
    child: Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

/// ① 週末の案を受け取る。「あとで」で閉じたら 7 日のあいだ出さず、2 回閉じたらもう出さない。
class _IntroCard extends ConsumerWidget {
  const _IntroCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return _Section(
      key: const Key('home.weekendIntro'),
      children: [
        const SizedBox(height: 14),
        Text(l.weekendIntroTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          l.weekendIntroBody,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            TextButton(
              key: const Key('home.weekendIntro.later'),
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurfaceVariant,
                minimumSize: const Size(0, 44),
              ),
              onPressed: () => ref
                  .read(dismissedHintsProvider.notifier)
                  .snooze(weekendIntroHint, ref.read(clockProvider)()),
              child: Text(l.weekendIntroLater),
            ),
            FilledButton(
              key: const Key('home.weekendIntro.start'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => _openSettings(context),
              child: Text(l.weekendIntroStart),
            ),
          ],
        ),
      ],
    );
  }
}

/// ② 今週末の案。押すと 12 週末の案。「この案で行く」は案を見ずにも押せる。
/// 日付は切符と同じ数字の書体で左に (12.6 と曜日)、天気はその右に。
class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.suggestion, required this.askGenres});

  final WeekendSuggestion suggestion;

  /// ③ 好きな過ごし方を選ぶ 1 行を、下に足す。
  final bool askGenres;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = suggestion;
    final first = s.stops.first;
    final soft = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final weather = s.weatherSummary;
    return _Section(
      key: const Key('home.weekend'),
      children: [
        InkWell(
          key: const Key('home.weekend.open'),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const WeekendScreen()),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label(context, l.weekendCardHeading),
                const SizedBox(height: 6),
                // 読み上げは「11月30日(土) 晴れ」とまとめて読む
                Semantics(
                  label: weekendDateLabel(l, s),
                  excludeSemantics: true,
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: TicketDate(s.date, size: 24),
                      ),
                      if (weather != null && weather.isNotEmpty)
                        Text(weather, style: soft),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  s.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  l.weekendFirstStop(
                    s.stops.length - 1,
                    first.startsAt,
                    first.name,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (s.reasons.firstOrNull case final why?)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${l.weekendWhyNow}  ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: why),
                      ],
                    ),
                    style: soft,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          // 文字を大きくしたときは、「別の案を見る」を次の行に回す
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              AcceptSuggestionButton(suggestion: s),
              if (s.canSkip)
                TextButton(
                  key: const Key('home.weekend.skip'),
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onSurfaceVariant,
                    minimumSize: const Size(0, 44),
                  ),
                  onPressed: () => showSkipSheet(context, s),
                  child: Text(l.weekendSkip),
                ),
            ],
          ),
        ),
        if (askGenres) ...[
          const Divider(height: 1),
          Padding(
            key: const Key('home.weekend.askGenres'),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(child: Text(l.weekendAskGenres, style: soft)),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => _openSettings(context),
                  child: Text(l.weekendAskGenresAction),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
