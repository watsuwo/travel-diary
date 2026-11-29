import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/hint_store.dart';
import '../domain/weekend.dart';
import '../state/app_controller.dart';
import '../state/weekend_controller.dart';
import 'format.dart';
import 'l10n.dart';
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

/// ① 週末の案を受け取る。「あとで」で閉じたら 7 日のあいだ出さず、2 回閉じたらもう出さない。
class _IntroCard extends ConsumerWidget {
  const _IntroCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Card(
      key: const Key('home.weekendIntro'),
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.weekendIntroTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(l.weekendIntroBody),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: const Key('home.weekendIntro.later'),
                  onPressed: () => ref
                      .read(dismissedHintsProvider.notifier)
                      .snooze(weekendIntroHint, ref.read(clockProvider)()),
                  child: Text(l.weekendIntroLater),
                ),
                FilledButton(
                  key: const Key('home.weekendIntro.start'),
                  onPressed: () => _openSettings(context),
                  child: Text(l.weekendIntroStart),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// ② 今週末の案。押すと 12 週末の案。「この案で行く」は案を見ずにも押せる。
class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.suggestion, required this.askGenres});

  final WeekendSuggestion suggestion;

  /// ③ 好きな過ごし方を選ぶ 1 行を、下に足す。
  final bool askGenres;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final s = suggestion;
    final first = s.stops.first;
    final soft = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      key: const Key('home.weekend'),
      color: theme.colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const Key('home.weekend.open'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const WeekendScreen()),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.weekendCardHeading, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(weekendDateLabel(l, s), style: soft),
                  const SizedBox(height: 2),
                  Text(
                    s.title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
            child: Row(
              children: [
                AcceptSuggestionButton(suggestion: s),
                const Spacer(),
                if (s.canSkip)
                  TextButton(
                    key: const Key('home.weekend.skip'),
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
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Row(
                children: [
                  Expanded(child: Text(l.weekendAskGenres, style: soft)),
                  TextButton(
                    onPressed: () => _openSettings(context),
                    child: Text(l.weekendAskGenresAction),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
