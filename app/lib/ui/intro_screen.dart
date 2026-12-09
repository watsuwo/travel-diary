import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'app_mark.dart';

/// 手帳を作った・招待コードで加わった直後に、使い方を 1 回だけ見せるか。
/// アプリの中だけで覚える (すでに使っている人には出さない。開き直したら出さない)。
final introPendingProvider = NotifierProvider<IntroPending, bool>(
  IntroPending.new,
);

class IntroPending extends Notifier<bool> {
  @override
  bool build() => false;

  void show() => state = true;

  void done() => state = false;
}

/// はじめての使い方 (docs/DESIGN.md「はじめての使い方」)。ペアリングのあと、ホームの前に 1 回だけ出す。
/// できることを 3 つの手順で見せ、「はじめる」でホームに進む。詳しくは設定の「使い方」。
class IntroScreen extends ConsumerWidget {
  const IntroScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget step(int n, IconData icon, String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: 48,
            child: Icon(icon, size: 28, color: scheme.primary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$n  $title',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                children: [
                  const Center(child: WalkingPair(PairPose.map, width: 124)),
                  Text(
                    l.introTitle,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(l.introLead, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 32),
                  step(1, Icons.ios_share, l.introStep1Title, l.introStep1Body),
                  step(
                    2,
                    Icons.event_available_outlined,
                    l.introStep2Title,
                    l.introStep2Body,
                  ),
                  step(
                    3,
                    Icons.photo_library_outlined,
                    l.introStep3Title,
                    l.introStep3Body,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l.introLater,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('intro.start'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      textStyle: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () =>
                        ref.read(introPendingProvider.notifier).done(),
                    child: Text(l.introStart),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
