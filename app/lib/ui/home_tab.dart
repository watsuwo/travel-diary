import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/anniversary.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import '../domain/questions.dart';
import '../state/app_controller.dart';
import 'format.dart';
import 'home_shell.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_detail_screen.dart';
import 'question_screen.dart';
import 'settings_screen.dart';
import 'unpair_screen.dart';

/// 02 ホーム。付き合って◯日、次のおでかけまで、思い出にする催促、1年前の今日、今日の質問。
/// ペアを解除したあとは、これらを出さずに、削除までの日数と書き出しだけを出す。
class HomeTab extends ConsumerWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final today = ref.watch(clockProvider)();
    final pair = data.pair!;
    final l = context.l10n;
    if (pair.isUnpaired) {
      return Scaffold(
        appBar: AppBar(
          title: Text(l.appTitle),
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
    final question = todayQuestion(data, today);

    return Scaffold(
      appBar: AppBar(
        title: Text(l.appTitle),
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
                  Text(l.homeTogether, style: theme.textTheme.bodyMedium),
                  Text(
                    l.homeDaysTogether(daysTogether(pair.startedOn, today)),
                    key: const Key('home.days'),
                    style: theme.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l.homeNextAnniversary(
                      anniversaryLabel(l, anniversary),
                      formatDate(l, anniversary.date),
                      formatRelative(l, anniversary.date, today),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.event),
              title: Text(next == null ? l.homeNoNextPlan : next.title),
              subtitle: Text(
                next == null
                    ? l.homeNoNextPlanHint
                    : formatDateWithRelative(l, next.date, today),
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
                title: Text(l.homeMakeMemoryPrompt(plan.title)),
                subtitle: Text(formatDate(l, plan.date)),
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
                title: Text(l.homeOnThisDay(today.year - m.date.year)),
                subtitle: Text(m.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MemoryDetailScreen(memoryId: m.id),
                  ),
                ),
              ),
            ),
          // 今日の質問は毎日あるので、ときどきしか出ない「思い出にする？」「1年前の今日」より下に置く
          if (question != null) QuestionCard(today: question),
          // 用意した質問を全部答え終えたら、カードの代わりに「これまでの質問」だけを置く
          if (question == null &&
              pair.isComplete &&
              answeredQuestions(data).isNotEmpty)
            const Align(
              alignment: Alignment.centerRight,
              child: QuestionHistoryButton(),
            ),
        ],
      ),
    );
  }
}

Widget _settingsButton(BuildContext context) => IconButton(
  tooltip: context.l10n.settingsTooltip,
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
    final l = context.l10n;
    final message = l.inviteMessage(pair.inviteCode);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.inviteTitle),
            const SizedBox(height: 8),
            SelectableText(
              pair.inviteCode,
              key: const Key('home.inviteCode'),
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(letterSpacing: 4),
            ),
            if (places > 0) Text(l.invitePlacesSaved(places)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.send),
                  label: Text(l.inviteSendLine),
                  onPressed: () => launchUrl(
                    Uri.parse(
                      'https://line.me/R/share?text=${Uri.encodeComponent(message)}',
                    ),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy),
                  label: Text(l.inviteCopy),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: message));
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(l.inviteCopied)));
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l.inviteServerNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
