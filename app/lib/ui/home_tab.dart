import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/anniversary.dart';
import '../domain/ids.dart';
import '../domain/models.dart';
import '../domain/partner_news.dart';
import '../domain/photo_key.dart';
import '../domain/planning.dart';
import '../domain/questions.dart';
import '../domain/special_days.dart';
import '../data/hint_store.dart';
import '../state/app_controller.dart';
import '../state/notification_controller.dart';
import 'birthday_pick.dart';
import 'format.dart';
import 'home_hero.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_detail_screen.dart';
import 'memory_photo.dart';
import 'place_detail_screen.dart';
import 'question_screen.dart';
import 'section_heading.dart';
import 'unpair_screen.dart';
import 'weekend_card.dart';

/// 02 ホーム (docs/DESIGN.md「02 ホーム: 見た目」)。いちばん上の面はおでかけの状態で主役を変え、
/// その下に今日の質問 (答えるまで)・これから・やること・相手の新着・あの日のこと。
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
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [UnpairedCard(pair: pair)],
        ),
      );
    }
    final next = nextPlan(data.plans, today);
    final startedOn = pair.startedOn;
    final anniversary = startedOn == null
        ? null
        : nextAnniversary(startedOn, today);
    final special = nextSpecialDay(data.specialDays, today);
    ref.watch(dismissedHintsProvider); // 閉じたらすぐ消す
    final showBirthdayPrompt =
        !ref
            .read(dismissedHintsProvider.notifier)
            .isDismissed(birthdayPromptHint) &&
        !data.specialDays.any(
          (d) => d.kind == SpecialDayKind.birthday && d.createdBy == data.uid,
        );
    final hints = ref.read(dismissedHintsProvider.notifier);
    final awaiting = plansAwaitingMemory(
      data.plans,
      data.memories,
      today,
      skipped: {
        for (final p in data.plans)
          if (hints.isDismissed(skipMemoryHint(p.id))) p.id,
      },
    );
    // おでかけの直後 (3 日以内) は、面に「思い出にする」を出す。ほかはやることの行に
    final nextIsToday = next != null && daysUntil(next.date, today) == 0;
    final justWent = nextIsToday ? null : justWentPlan(awaiting, today);
    // これから: 面に出した予定のほかの予定 (近い順に 3 つまで) と、1 か月以内の記念日・誕生日
    final heroPlanId = justWent == null ? next?.id : null;
    final laterPlans =
        data.plans
            .where(
              (p) => !p.date.isBefore(dateOnly(today)) && p.id != heroPlanId,
            )
            .toList()
          ..sort(comparePlans);
    final upcoming = <UpcomingItem>[
      for (final p in [
        ...laterPlans.where((p) => daysUntil(p.date, today) == 0),
        ...laterPlans.where((p) => daysUntil(p.date, today) > 0).take(3),
      ])
        (
          key: Key('home.upcoming.${p.id}'),
          icon: Icons.event,
          special: false,
          title: [?p.startTime, p.title].join('  '),
          date: p.date,
        ),
    ];
    if (anniversary != null && daysUntil(anniversary.date, today) <= 30) {
      upcoming.add((
        key: const Key('home.nextAnniversary'),
        icon: Icons.flag_outlined,
        special: true,
        title: anniversaryLabel(l, anniversary),
        date: anniversary.date,
      ));
    }
    if (special != null && daysUntil(special.date, today) <= 30) {
      upcoming.add((
        key: const Key('home.nextSpecialDay'),
        icon: special.day.kind == SpecialDayKind.birthday
            ? Icons.cake_outlined
            : Icons.flag_outlined,
        special: true,
        title: specialDayLabel(l, special.day, special.date),
        date: special.date,
      ));
    }
    upcoming.sort((a, b) => a.date.compareTo(b.date));
    final todayItems = upcoming
        .where((item) => daysUntil(item.date, today) == 0)
        .toList();
    final futureItems = upcoming
        .where((item) => daysUntil(item.date, today) > 0)
        .toList();
    final todayCard = UpcomingCard(
      key: const Key('home.today'),
      title: l.calendarToday,
      items: todayItems,
    );
    // 相手が残した思い出に、自分の写真も足してもらう (1 つだけ出す)
    final forPhotos = partnerMemoriesForPhotos(
      data.memories,
      data.uid,
      today,
      dismissed: {
        for (final m in data.memories)
          if (hints.isDismissed(addPhotosHint(m.id))) m.id,
      },
    ).take(1);
    final lookBack = lookBackMemories(data.memories, today);
    // 懐かしむ思い出がない日は、前の思い出から 1 つ
    final ofTheDay = lookBack.isEmpty
        ? memoryOfTheDay(data.memories, today)
        : null;
    final news = partnerNews(data, today);
    final question = todayQuestion(data, today);
    // 自分がまだ答えていない (答える番がある) か
    final askMe =
        question?.stage == QuestionStage.open ||
        question?.stage == QuestionStage.partnerAnswered;
    ref.watch(notificationsProvider); // 許可・閉じたことが変わったら出し直す
    final showNotificationPrompt = ref
        .read(notificationsProvider.notifier)
        .shouldShowPrompt(pairComplete: pair.isComplete);

    final partnerName =
        pair.names[pair.partnerOf(data.uid)] ?? l.placePartnerFallback;
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (todayItems.isNotEmpty && !nextIsToday) ...[
            todayCard,
            const SizedBox(height: 8),
          ],
          HomeHero(next: next, justWent: justWent),
          if (todayItems.isNotEmpty && nextIsToday) todayCard,
          const SizedBox(height: 8),
          // 相手がまだいなければ、招待がいちばん大事なので、すぐ下に置く
          if (!pair.isComplete) _InviteCard(pair: pair),
          // 週末の案は、次のおでかけのすぐ下 (今週末がもう決まっていれば出さない)
          const WeekendHomeCard(),
          // まだ答えていない今日の質問は、毎日開く理由なので目立たせる
          if (question != null && askMe)
            TodayQuestionCard(today: question, partnerName: partnerName),
          UpcomingCard(
            key: const Key('home.upcoming'),
            title: l.homeUpcomingTitle,
            items: futureItems,
          ),
          // やること: 自分が手を動かすものを、同じ形の行で 1 つのカードにまとめる
          // (思い出にする・写真を足す・通知・誕生日)。急ぐものから並べる
          _TodoGroup(
            title: l.homeTodoTitle,
            rows: [
              for (final plan in awaiting.where((p) => p != justWent).take(3))
                _TodoRow(
                  key: Key('home.makeMemory.${plan.id}'),
                  icon: Icons.add_a_photo_outlined,
                  doLabel: l.homeMakeMemoryDo,
                  title: l.homeMakeMemoryPrompt(plan.title),
                  subtitle: [
                    formatDate(l, plan.date),
                    ?plan.startTime,
                  ].join(' '),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MakeMemoryScreen(fromPlan: plan),
                    ),
                  ),
                  // 中止になった・行かなかった予定は、押すともう聞かない
                  action: (
                    key: Key('home.skipMemory.${plan.id}'),
                    label: l.homeMakeMemorySkip,
                    onPressed: () => hints.dismiss(skipMemoryHint(plan.id)),
                  ),
                ),
              for (final m in forPhotos)
                _TodoRow(
                  key: Key('home.addPhotos.${m.id}'),
                  tapKey: Key('home.addPhotos.add.${m.id}'),
                  icon: Icons.add_a_photo_outlined,
                  doLabel: l.homeAddPhotosDo,
                  title: l.homeAddPhotosTitle(m.title),
                  subtitle: l.homeAddPhotosShort(
                    pair.names[m.createdBy] ?? l.placePartnerFallback,
                  ),
                  onTap: () async {
                    final picked = await ref.read(photoPickerProvider)();
                    if (picked.isEmpty) return;
                    await ref
                        .read(appControllerProvider.notifier)
                        .addMemoryPhotos(m, picked);
                    await hints.dismiss(addPhotosHint(m.id));
                  },
                  action: (
                    key: Key('home.addPhotos.close.${m.id}'),
                    label: l.homeWelcomeClose,
                    onPressed: () => hints.dismiss(addPhotosHint(m.id)),
                  ),
                ),
              // 相手が加わって、知らせる意味が出てから聞く (はじめて開いたときには聞かない)
              if (showNotificationPrompt)
                _TodoRow(
                  key: const Key('home.notificationPrompt'),
                  tapKey: const Key('home.notificationPrompt.enable'),
                  icon: Icons.notifications_none,
                  doLabel: l.notificationPromptEnable,
                  title: l.notificationPromptTitle(partnerName),
                  subtitle: l.notificationPromptBody,
                  onTap: ref
                      .read(notificationsProvider.notifier)
                      .requestPermission,
                  action: (
                    key: const Key('home.notificationPrompt.later'),
                    label: l.notificationPromptLater,
                    onPressed: ref
                        .read(notificationsProvider.notifier)
                        .dismissPrompt,
                  ),
                ),
              if (showBirthdayPrompt)
                _TodoRow(
                  key: const Key('home.birthdayPrompt'),
                  tapKey: const Key('home.birthdayPrompt.add'),
                  icon: Icons.cake_outlined,
                  doLabel: l.homeBirthdayPromptAdd,
                  title: l.homeBirthdayPromptTitle,
                  subtitle: l.homeBirthdayPromptBody,
                  onTap: () => pickMyBirthday(context, ref),
                  action: (
                    key: const Key('home.birthdayPrompt.later'),
                    label: l.homeBirthdayPromptLater,
                    onPressed: () => hints.dismiss(birthdayPromptHint),
                  ),
                ),
            ],
          ),
          // 今日の質問に答える前でも、これまでの質問は見られるようにする
          if (question != null && askMe && answeredQuestions(data).isNotEmpty)
            const Align(
              alignment: Alignment.centerRight,
              child: QuestionHistoryButton(),
            ),
          if (news.isNotEmpty)
            _PartnerNewsCard(partner: partnerName, items: news, today: today),
          // 懐かしむ: 写真を添えて、眺めるものとして並べる
          if (lookBack.isNotEmpty || ofTheDay != null) ...[
            SectionHeading(l.homeMemoriesTitle),
            for (final (:memory, :ago) in lookBack)
              _LookBackCard(
                key: Key('home.lookBack.${memory.id}'),
                memory: memory,
                label: switch (ago) {
                  MonthsAgo(:final months) => l.homeMonthsAgo(months),
                  YearsAgo(:final years) => l.homeOnThisDay(years),
                },
              ),
            if (ofTheDay case final m?)
              _LookBackCard(
                key: const Key('home.ofTheDay'),
                memory: m,
                label: l.homeFromMemories,
              ),
          ],
          // 今日の質問は、答えたあと (相手を待つ・答え合わせ) は急がないので、いちばん下に置く
          if (question != null && !askMe) ...[
            SectionHeading(l.questionTodayTitle),
            QuestionCard(today: question),
          ],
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
    return Column(
      key: const Key('home.partnerNews'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(l.homePartnerNewsTitle(partner)),
        Card(
          child: Column(
            children: [
              for (final (i, it) in items.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 76),
                // 読むもの: 左に写真 (なければ種類のアイコン)、右は「›」。操作の札は付けない
                _NewsRow(
                  key: Key('home.partnerNews.${it.id}'),
                  item: it,
                  subtitle: switch (it.kind) {
                    NewsKind.place => l.homePartnerNewsPlace(
                      formatRelative(l, it.at, today),
                    ),
                    NewsKind.memory => l.homePartnerNewsMemory(
                      formatRelative(l, it.at, today),
                    ),
                  },
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => switch (it.kind) {
                        NewsKind.place => PlaceDetailScreen(placeId: it.id),
                        NewsKind.memory => MemoryDetailScreen(memoryId: it.id),
                      },
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// 閉じた案内の名前 (端末に記録する)。変えると、閉じた案内がまた出る。
const birthdayPromptHint = 'birthdayPrompt';

/// 「行かなかった」を押した予定 (もう「思い出にする？」を出さない)。
String skipMemoryHint(String planId) => 'skipMemory.$planId';

/// この端末で「行かなかった」を押した予定 (閉じた案内の一覧から取り出す)。
Set<String> skippedPlanIds(Set<String> dismissed) => {
  for (final h in dismissed)
    if (h.startsWith('skipMemory.')) h.substring('skipMemory.'.length),
};

/// 「あなたの写真も足す？」を閉じた・足した思い出。
String addPhotosHint(String memoryId) => 'addPhotos.$memoryId';

/// やることのまとまり。見出しと、同じ形の行を 1 枚のカードに並べる。行がなければ何も出さない。
class _TodoGroup extends StatelessWidget {
  const _TodoGroup({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const Key('home.todo'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(title),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 68),
                row,
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// やることの 1 行。左に丸いアイコン、題と短い説明、その下に主な操作の札 (塗り) と、「あとで」などの文字ボタン。
/// 行のどこを押しても主な操作になる。操作の札があることで、読むだけの新着の行と見分ける。
class _TodoRow extends StatelessWidget {
  const _TodoRow({
    super.key,
    required this.icon,
    required this.title,
    required this.doLabel,
    required this.onTap,
    this.subtitle,
    this.action,
    this.tapKey,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// 主な操作の札の文字 (「思い出にする」「写真を足す」「オンにする」「登録」)。
  final String doLabel;
  final VoidCallback onTap;

  /// 主な操作の札の key。
  final Key? tapKey;

  /// 文字ボタン (「行かなかった」「閉じる」「あとで」)。
  final ({Key key, String label, VoidCallback onPressed})? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: scheme.secondaryContainer,
              child: Icon(icon, size: 20, color: scheme.primary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (subtitle case final s?)
                    Text(
                      s,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [
                      FilledButton.tonal(
                        key: tapKey,
                        onPressed: onTap,
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Text(doLabel),
                      ),
                      if (action case final a?)
                        TextButton(
                          key: a.key,
                          onPressed: a.onPressed,
                          style: TextButton.styleFrom(
                            foregroundColor: scheme.onSurfaceVariant,
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Text(a.label),
                        ),
                    ],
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

/// 相手の新着の 1 行。左に角丸の写真 (思い出に写真があれば。なければ種類のアイコン)、題 (太く) と説明、右に「›」。
/// やることの行と違い、操作の札は付けない (読むもの。押すと詳細)。
class _NewsRow extends StatelessWidget {
  const _NewsRow({
    super.key,
    required this.item,
    required this.subtitle,
    required this.onTap,
  });

  final NewsItem item;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final photo = item.photo;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox.square(
                dimension: 52,
                child: photo != null
                    ? MemoryPhoto(photo)
                    : ColoredBox(
                        color: scheme.secondaryContainer,
                        child: Icon(switch (item.kind) {
                          NewsKind.place => placeTagIcon(item.tag),
                          NewsKind.memory => Icons.photo_outlined,
                        }, color: scheme.primary),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// 懐かしむ思い出。左に写真 (なければアイコン)、何前の今日かと名前。押すと思い出を開く。
class _LookBackCard extends StatelessWidget {
  const _LookBackCard({super.key, required this.memory, required this.label});

  final Memory memory;
  final String label;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MemoryDetailScreen(memoryId: memory.id),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 88,
              height: 88,
              child: memory.photos.isNotEmpty
                  ? MemoryPhoto(memory.photos.first)
                  : ColoredBox(
                      color: scheme.secondaryContainer,
                      child: Icon(Icons.history, color: scheme.primary),
                    ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    memory.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    formatDateWithYear(l, memory.date),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// 相手が未参加のとき、招待コードを見せて LINE で送れるようにする。
/// サーバーにつないだ版では、コードの有効期限 (発行から 24 時間) を書き、再発行できるようにする。
class _InviteCard extends ConsumerWidget {
  const _InviteCard({required this.pair});

  final Pair pair;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(appControllerProvider.notifier);
    final online = controller.canJoinByCode;
    final expired = online && pair.inviteExpired(DateTime.now());
    final l = context.l10n;
    final small = Theme.of(context).textTheme.bodySmall;
    // 招待のメッセージには、写真の鍵も入れる (相手の端末だけに渡り、サーバーは通らない)
    final photoKey = ref.watch(photoKeyProvider(pair.id)).value;
    final message = l.inviteMessage(
      photoKey == null
          ? formatInviteCode(pair.inviteCode)
          : formatInviteToken(pair.inviteCode, photoKey),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.inviteTitle),
            const SizedBox(height: 8),
            SelectableText(
              formatInviteCode(pair.inviteCode),
              key: const Key('home.inviteCode'),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                letterSpacing: 4,
                decoration: expired ? TextDecoration.lineThrough : null,
              ),
            ),
            if (expired)
              Text(
                l.inviteExpired,
                key: const Key('home.inviteExpired'),
                style: small?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              )
            else if (online)
              Text(
                l.inviteLifetime,
                key: const Key('home.inviteLifetime'),
                style: small,
              ),
            const SizedBox(height: 8),
            if (!expired)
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
            if (photoKey != null && !expired)
              Text(
                l.invitePhotoKeyNote,
                key: const Key('home.invitePhotoKeyNote'),
                style: small,
              ),
            if (online)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('home.inviteReissue'),
                  icon: const Icon(Icons.refresh),
                  label: Text(l.inviteReissue),
                  onPressed: () async {
                    await controller.reissueInviteCode();
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(l.inviteReissued)));
                    }
                  },
                ),
              )
            else ...[
              const SizedBox(height: 4),
              Text(l.inviteServerNote, style: small),
            ],
          ],
        ),
      ),
    );
  }
}
