import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/anniversary.dart';
import '../domain/models.dart';
import '../domain/partner_news.dart';
import '../domain/planning.dart';
import '../domain/questions.dart';
import '../domain/special_days.dart';
import '../data/hint_store.dart';
import '../state/app_controller.dart';
import '../state/notification_controller.dart';
import 'format.dart';
import 'home_shell.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'date_pick_screen.dart';
import 'memory_detail_screen.dart';
import 'place_detail_screen.dart';
import 'question_screen.dart';
import 'settings_screen.dart';
import 'special_days_screen.dart';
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
    final special = nextSpecialDay(data.specialDays, today);
    ref.watch(dismissedHintsProvider); // 閉じたらすぐ消す
    final showBirthdayPrompt =
        !ref
            .read(dismissedHintsProvider.notifier)
            .isDismissed(birthdayPromptHint) &&
        !data.specialDays.any(
          (d) => d.kind == SpecialDayKind.birthday && d.createdBy == data.uid,
        );
    final awaiting = plansAwaitingMemory(data.plans, data.memories, today);
    final onThisDay = memoriesOnThisDay(data.memories, today);
    final news = partnerNews(data, today);
    final question = todayQuestion(data, today);
    ref.watch(notificationsProvider); // 許可・閉じたことが変わったら出し直す
    final showNotificationPrompt = ref
        .read(notificationsProvider.notifier)
        .shouldShowPrompt(pairComplete: pair.isComplete);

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
                  // 誕生日などの記念日は、1 か月以内になったら出す
                  if (special != null && daysUntil(special.date, today) <= 30)
                    Text(
                      l.homeNextSpecialDay(
                        specialDayLabel(l, special.day, special.date),
                        formatDate(l, special.date),
                        formatRelative(l, special.date, today),
                      ),
                      key: const Key('home.nextSpecialDay'),
                    ),
                ],
              ),
            ),
          ),
          Card(
            child: ListTile(
              key: const Key('home.nextPlan'),
              leading: const Icon(Icons.event),
              title: Text(next == null ? l.homeNoNextPlan : next.title),
              subtitle: Text(
                next == null
                    ? l.homeNoNextPlanHint
                    : formatDateWithRelative(l, next.date, today),
              ),
              trailing: const Icon(Icons.chevron_right),
              // 未定なら行きたい場所から決める。決まっていればカレンダーのその日を開く
              onTap: () {
                final shell = context.findAncestorStateOfType<HomeShellState>();
                if (next == null) {
                  shell?.select(2);
                } else {
                  shell?.showOnCalendar(next.date);
                }
              },
            ),
          ),
          // 「この日どう？」。相手から届いたものは返事が要るので、上のほうに置く
          if (!pair.isUnpaired)
            for (final p in data.proposals)
              _ProposalCard(
                proposal: p,
                mine: p.createdBy == data.uid,
                partner:
                    pair.names[pair.partnerOf(data.uid)] ??
                    l.placePartnerFallback,
              ),
          if (news.isNotEmpty)
            _PartnerNewsCard(
              partner:
                  pair.names[pair.partnerOf(data.uid)] ??
                  l.placePartnerFallback,
              items: news,
              today: today,
            ),
          if (!pair.isComplete) _InviteCard(pair: pair),
          // 相手が加わって、知らせる意味が出てから聞く (はじめて開いたときには聞かない)
          if (showNotificationPrompt)
            _NotificationPromptCard(
              partner:
                  pair.names[pair.partnerOf(data.uid)] ??
                  l.placePartnerFallback,
            ),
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
          // 思い出にする催促などより下。急ぎではないので
          if (showBirthdayPrompt) const _BirthdayPromptCard(),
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

/// 「この日どう？」のカード (docs/DESIGN.md の「06 日付を選ぶ: この日どう？」)。
/// 相手から届いたもの: 日付を押すと予定に入る。自分が送ったもの: 返事を待つあいだは取り消せる。断られたら、別の日を探すか閉じる。
class _ProposalCard extends ConsumerWidget {
  const _ProposalCard({
    required this.proposal,
    required this.mine,
    required this.partner,
  });

  final Proposal proposal;
  final bool mine;
  final String partner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final ctrl = ref.read(appControllerProvider.notifier);
    final p = proposal;
    // 自分が送って、まだ返事がない (断られたものは下で出す)
    final waiting = mine && !p.isDeclined;
    // 相手から届いて断ったものは、相手が片づけるまで自分には出さない
    if (!mine && p.isDeclined) return const SizedBox.shrink();
    final summary = p.dates.length > 1
        ? l.homeProposalMany(p.title, formatDate(l, p.dates.first))
        : l.homeProposalOne(p.title, formatDate(l, p.dates.first));
    final title = !mine
        ? l.homeProposalReceived(partner)
        : waiting
        ? l.homeProposalWaiting(partner)
        : l.homeProposalDeclined(partner);
    return Card(
      key: Key('home.proposal.${p.id}'),
      color: mine ? null : theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(mine ? summary : p.title),
            if (!mine) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in p.dates)
                    FilledButton(
                      key: Key('home.proposal.${p.id}.${ymd(d)}'),
                      onPressed: () => ctrl.acceptProposal(p, d),
                      child: Text(formatDate(l, d)),
                    ),
                ],
              ),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!mine)
                  TextButton(
                    key: Key('home.proposal.${p.id}.decline'),
                    onPressed: () => ctrl.declineProposal(p),
                    child: Text(l.homeProposalDecline),
                  )
                else if (waiting)
                  TextButton(
                    key: Key('home.proposal.${p.id}.cancel'),
                    onPressed: () => ctrl.deleteProposal(p.id),
                    child: Text(l.homeProposalCancel),
                  )
                else ...[
                  TextButton(
                    key: Key('home.proposal.${p.id}.close'),
                    onPressed: () => ctrl.deleteProposal(p.id),
                    child: Text(l.homeProposalClose),
                  ),
                  if (ref
                          .watch(appControllerProvider)
                          .value
                          ?.placeById(p.placeId)
                      case final place?)
                    FilledButton(
                      key: Key('home.proposal.${p.id}.another'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => DatePickScreen(place: place),
                        ),
                      ),
                      child: Text(l.homeProposalFindAnother),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 相手が最近保存した場所・残した思い出 (7 日以内、3 つまで)。押すとその詳細を開く。
class _PartnerNewsCard extends StatelessWidget {
  const _PartnerNewsCard({
    required this.partner,
    required this.items,
    required this.today,
  });

  final String partner;
  final List<NewsItem> items;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Card(
      key: const Key('home.partnerNews'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              l.homePartnerNewsTitle(partner),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final it in items)
            ListTile(
              key: Key('home.partnerNews.${it.id}'),
              leading: Icon(switch (it.kind) {
                NewsKind.place => Icons.place_outlined,
                NewsKind.memory => Icons.photo_outlined,
              }),
              title: Text(
                it.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(switch (it.kind) {
                NewsKind.place => l.homePartnerNewsPlace(
                  formatRelative(l, it.at, today),
                ),
                NewsKind.memory => l.homePartnerNewsMemory(
                  formatRelative(l, it.at, today),
                ),
              }),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => switch (it.kind) {
                    NewsKind.place => PlaceDetailScreen(placeId: it.id),
                    NewsKind.memory => MemoryDetailScreen(memoryId: it.id),
                  },
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// 通知の許可を求めるカード。「オンにする」を押してから、システムの許可のダイアログを出す。
class _NotificationPromptCard extends ConsumerWidget {
  const _NotificationPromptCard({required this.partner});

  final String partner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final ctrl = ref.read(notificationsProvider.notifier);
    return Card(
      key: const Key('home.notificationPrompt'),
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.notificationPromptTitle(partner),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(l.notificationPromptBody),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: const Key('home.notificationPrompt.later'),
                  onPressed: ctrl.dismissPrompt,
                  child: Text(l.notificationPromptLater),
                ),
                FilledButton(
                  key: const Key('home.notificationPrompt.enable'),
                  onPressed: ctrl.requestPermission,
                  child: Text(l.notificationPromptEnable),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 閉じた案内の名前 (端末に記録する)。変えると、閉じた案内がまた出る。
const birthdayPromptHint = 'birthdayPrompt';

/// 自分の誕生日をまだ登録していないとき、登録をすすめる。「あとで」で閉じると、もう出さない。
class _BirthdayPromptCard extends ConsumerWidget {
  const _BirthdayPromptCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return Card(
      key: const Key('home.birthdayPrompt'),
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.homeBirthdayPromptTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(l.homeBirthdayPromptBody),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: const Key('home.birthdayPrompt.later'),
                  onPressed: () => ref
                      .read(dismissedHintsProvider.notifier)
                      .dismiss(birthdayPromptHint),
                  child: Text(l.homeBirthdayPromptLater),
                ),
                FilledButton(
                  key: const Key('home.birthdayPrompt.add'),
                  onPressed: () => showSpecialDaySheet(
                    context,
                    kind: SpecialDayKind.birthday,
                  ),
                  child: Text(l.homeBirthdayPromptAction),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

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
