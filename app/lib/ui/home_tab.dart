import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/anniversary.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import '../state/app_controller.dart';
import 'format.dart';
import 'home_shell.dart';
import 'make_memory_screen.dart';
import 'memory_detail_screen.dart';
import 'settings_screen.dart';
import 'unpair_screen.dart';

/// 02 ホーム。付き合って◯日、次のおでかけまで、思い出にする催促、1年前の今日。
/// ペアを解除したあとは、これらを出さずに、削除までの日数と書き出しだけを出す。
class HomeTab extends ConsumerWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    final pair = data.pair!;
    if (pair.isUnpaired) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('おでかけ手帳'),
          actions: [_settingsButton(context)],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [UnpairedCard(pair: pair)],
        ),
      );
    }
    final theme = Theme.of(context);
    final next = nextPlan(data.plans, today);
    final anniversary = nextAnniversary(pair.startedOn, today);
    final awaiting = plansAwaitingMemory(data.plans, data.memories, today);
    final onThisDay = memoriesOnThisDay(data.memories, today);

    return Scaffold(
      appBar: AppBar(
        title: const Text('おでかけ手帳'),
        actions: [_settingsButton(context)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('付き合って', style: theme.textTheme.bodyMedium),
                  Text(
                    '${daysTogether(pair.startedOn, today)}日目',
                    key: const Key('home.days'),
                    style: theme.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '次は ${anniversary.label}(${formatDate(anniversary.date)}・${formatRelative(anniversary.date, today)})',
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.event),
              title: Text(next == null ? '次のおでかけは未定' : next.title),
              subtitle: Text(
                next == null
                    ? '行きたい場所から「この日行く」で予定にできます'
                    : '${formatDate(next.date)}・${formatRelative(next.date, today)}',
              ),
              trailing: next == null ? const Icon(Icons.chevron_right) : null,
              onTap: next == null
                  ? () => context
                        .findAncestorStateOfType<HomeShellState>()
                        ?.select(2)
                  : null,
            ),
          ),
          if (!pair.isComplete) _InviteCard(pair: pair),
          for (final plan in awaiting.take(3))
            Card(
              color: theme.colorScheme.secondaryContainer,
              child: ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text('「${plan.title}」を思い出にする？'),
                subtitle: Text(formatDate(plan.date)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MakeMemoryScreen(fromPlan: plan),
                  ),
                ),
              ),
            ),
          for (final m in onThisDay)
            Card(
              child: ListTile(
                leading: const Icon(Icons.history),
                title: Text('${today.year - m.date.year}年前の今日'),
                subtitle: Text(m.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MemoryDetailScreen(memoryId: m.id),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Widget _settingsButton(BuildContext context) => IconButton(
  tooltip: '設定',
  icon: const Icon(Icons.settings_outlined),
  onPressed: () => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
);

/// 相手が未参加のとき、招待コードを見せて LINE で送れるようにする。
class _InviteCard extends ConsumerWidget {
  const _InviteCard({required this.pair});

  final Pair pair;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(appControllerProvider).requireValue.places.length;
    final message = 'おでかけ手帳でいっしょに行きたい場所を貯めよう。招待コード: ${pair.inviteCode}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('相手を招待する'),
            const SizedBox(height: 8),
            SelectableText(
              pair.inviteCode,
              key: const Key('home.inviteCode'),
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(letterSpacing: 4),
            ),
            if (places > 0) Text('行きたい場所が $places件 たまっています'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.send),
                  label: const Text('LINEで送る'),
                  onPressed: () => launchUrl(
                    Uri.parse(
                      'https://line.me/R/share?text=${Uri.encodeComponent(message)}',
                    ),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy),
                  label: const Text('コピー'),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: message));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('招待のメッセージをコピーしました')),
                      );
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '相手の参加は、サーバーとつないだあとに使えるようになります。',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
