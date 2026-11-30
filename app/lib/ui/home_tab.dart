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
import 'how_to_screen.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_detail_screen.dart';
import 'place_detail_screen.dart';
import 'question_screen.dart';
import 'special_days_screen.dart';
import 'section_heading.dart';
import 'unpair_screen.dart';
import 'weekend_card.dart';

/// 02 ホーム。次のおでかけ、思い出にする催促、1年前の今日、今日の質問。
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
    final theme = Theme.of(context);
    final next = nextPlan(data.plans, today);
    final startedOn = pair.startedOn;
    final anniversary = startedOn == null
        ? null
        : nextAnniversary(startedOn, today);
    final special = nextSpecialDay(data.specialDays, today);
    ref.watch(dismissedHintsProvider); // 閉じたらすぐ消す
    final showWelcome = !ref
        .read(dismissedHintsProvider.notifier)
        .isDismissed(welcomeHint);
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
          _NextOutingHero(
            plan: next,
            today: today,
            anniversary: anniversary == null
                ? null
                : l.homeNextAnniversary(
                    anniversaryLabel(l, anniversary),
                    formatDate(l, anniversary.date),
                    formatRelative(l, anniversary.date, today),
                  ),
            // 誕生日などの記念日は、1 か月以内になったら出す
            special: special != null && daysUntil(special.date, today) <= 30
                ? l.homeNextSpecialDay(
                    specialDayLabel(l, special.day, special.date),
                    formatDate(l, special.date),
                    formatRelative(l, special.date, today),
                  )
                : null,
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
          const SizedBox(height: 8),
          // はじめての人への短い案内。閉じたら、もう出さない (詳しくは設定の「使い方」)
          if (showWelcome) const _WelcomeCard(),
          // 週末の案は、次のおでかけのすぐ下 (今週末がもう決まっていれば出さない)
          const WeekendHomeCard(),
          if (news.isNotEmpty)
            _PartnerNewsCard(partner: partnerName, items: news, today: today),
          if (!pair.isComplete) _InviteCard(pair: pair),
          // 相手が加わって、知らせる意味が出てから聞く (はじめて開いたときには聞かない)
          if (showNotificationPrompt)
            _NotificationPromptCard(
              partner:
                  pair.names[pair.partnerOf(data.uid)] ??
                  l.placePartnerFallback,
            ),
          // まだ自分が答えていない今日の質問は、「思い出にする？」「1年前の今日」より上に出す
          // (下まで送らなくても気づけるように。新着と、はじめの設定の案内よりは下)
          if (question != null && askMe) QuestionCard(today: question),
          for (final plan in awaiting.take(3))
            Card(
              color: theme.colorScheme.secondaryContainer,
              child: ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(l.homeMakeMemoryPrompt(plan.title)),
                subtitle: Text(formatDate(l, plan.date)),
                // 中止になった・行かなかった予定は、押すともう聞かない
                trailing: TextButton(
                  key: Key('home.skipMemory.${plan.id}'),
                  onPressed: () => ref
                      .read(dismissedHintsProvider.notifier)
                      .dismiss(skipMemoryHint(plan.id)),
                  child: Text(l.homeMakeMemorySkip),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MakeMemoryScreen(fromPlan: plan),
                  ),
                ),
              ),
            ),
          for (final m in forPhotos) _AddPhotosCard(memory: m),
          for (final (:memory, :ago) in lookBack)
            Card(
              child: ListTile(
                key: Key('home.lookBack.${memory.id}'),
                leading: const Icon(Icons.history),
                title: Text(switch (ago) {
                  MonthsAgo(:final months) => l.homeMonthsAgo(months),
                  YearsAgo(:final years) => l.homeOnThisDay(years),
                }),
                subtitle: Text(memory.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MemoryDetailScreen(memoryId: memory.id),
                  ),
                ),
              ),
            ),
          if (ofTheDay case final m?)
            Card(
              child: ListTile(
                key: const Key('home.ofTheDay'),
                leading: const Icon(Icons.auto_awesome_outlined),
                title: Text(l.homeFromMemories),
                subtitle: Text(
                  [
                    formatDateWithYear(l, m.date),
                    m.title,
                  ].join(l.listSeparator),
                ),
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
          // 答えたあと (相手を待つ・答え合わせ) は急がないので、ほかのカードより下に置く
          if (question != null && !askMe) QuestionCard(today: question),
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
                if (i > 0) const Divider(height: 1, indent: 56),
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
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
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

/// はじめての人への案内 (ホームのいちばん上)。
const welcomeHint = 'welcome';

/// 「行かなかった」を押した予定 (もう「思い出にする？」を出さない)。
String skipMemoryHint(String planId) => 'skipMemory.$planId';

/// 「あなたの写真も足す？」を閉じた・足した思い出。
String addPhotosHint(String memoryId) => 'addPhotos.$memoryId';

/// 相手が残した思い出に、自分の写真も足してもらう。足したら・閉じたら、その思い出では出さない。
class _AddPhotosCard extends ConsumerWidget {
  const _AddPhotosCard({required this.memory});

  final Memory memory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final data = ref.watch(appControllerProvider).requireValue;
    final partner =
        data.pair?.names[memory.createdBy] ?? l.placePartnerFallback;
    final hints = ref.read(dismissedHintsProvider.notifier);
    return Card(
      key: Key('home.addPhotos.${memory.id}'),
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.homeAddPhotosTitle(memory.title),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(l.homeAddPhotosBody(partner)),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: Key('home.addPhotos.close.${memory.id}'),
                  onPressed: () => hints.dismiss(addPhotosHint(memory.id)),
                  child: Text(l.homeWelcomeClose),
                ),
                FilledButton.tonalIcon(
                  key: Key('home.addPhotos.add.${memory.id}'),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(l.memoriesAddPhotoTooltip),
                  onPressed: () async {
                    final picked = await ref.read(photoPickerProvider)();
                    if (picked.isEmpty) return;
                    await ref
                        .read(appControllerProvider.notifier)
                        .addMemoryPhotos(memory, picked);
                    await hints.dismiss(addPhotosHint(memory.id));
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// はじめての人への案内。できることを 3 行で書き、詳しくは「使い方」に任せる。
class _WelcomeCard extends ConsumerWidget {
  const _WelcomeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
    return Card(
      key: const Key('home.welcome'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.homeWelcomeTitle, style: theme.textTheme.titleMedium),
            line(Icons.ios_share, l.homeWelcomeShare),
            line(Icons.event_available_outlined, l.homeWelcomePlan),
            line(Icons.photo_library_outlined, l.homeWelcomeMemory),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: const Key('home.welcome.close'),
                  onPressed: () => ref
                      .read(dismissedHintsProvider.notifier)
                      .dismiss(welcomeHint),
                  child: Text(l.homeWelcomeClose),
                ),
                FilledButton.tonal(
                  key: const Key('home.welcome.more'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const HowToScreen(),
                    ),
                  ),
                  child: Text(l.homeWelcomeMore),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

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
/// サーバーにつないだ版では、コードの有効期限 (発行から 7 日) を見せ、再発行できるようにする。
class _InviteCard extends ConsumerWidget {
  const _InviteCard({required this.pair});

  final Pair pair;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(appControllerProvider).requireValue.places.length;
    final controller = ref.read(appControllerProvider.notifier);
    final online = controller.canJoinByCode;
    final expired = online && pair.inviteExpired(DateTime.now());
    final expiresAt = pair.inviteExpiresAt;
    final l = context.l10n;
    final small = Theme.of(context).textTheme.bodySmall;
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
            else if (online && expiresAt != null)
              Text(
                l.inviteExpiresAt(formatDateTime(l, expiresAt)),
                key: const Key('home.inviteExpiresAt'),
                style: small,
              ),
            if (places > 0) Text(l.invitePlacesSaved(places)),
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

/// 四角い点の道 (アイコンの道と同じ形の点)。
class _Route extends StatelessWidget {
  const _Route({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 4,
    width: double.infinity,
    child: CustomPaint(painter: _RoutePainter(color)),
  );
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 0.0; x + 4 <= size.width; x += 10) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 4, 4), paint);
    }
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) => oldDelegate.color != color;
}

/// ホームのいちばん上。次のおでかけを、アイコンと同じテラコッタの地に大きく出す。
/// 四角い点の道で区切り、その下に次の記念日と、1 か月以内の誕生日などを並べる。
/// 押すと、決まっていればカレンダーのその日、未定なら行きたい場所を開く。
class _NextOutingHero extends StatelessWidget {
  const _NextOutingHero({
    required this.plan,
    required this.today,
    required this.anniversary,
    required this.onTap,
    this.special,
  });

  final Plan? plan;
  final DateTime today;
  final String? anniversary;
  final String? special;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final on = scheme.onPrimaryContainer;
    final p = plan;
    final soft = on.withValues(alpha: 0.85);

    Widget line(IconData icon, String text, Key? key) => Row(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: scheme.tertiary),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(color: on),
          ),
        ),
      ],
    );

    final outing = p == null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.homeNoNextPlan,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: on,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l.homeNoNextPlanHint,
                style: theme.textTheme.bodyMedium?.copyWith(color: soft),
              ),
            ],
          )
        : Semantics(
            // 読み上げは「場所、5月4日(土)・あと3日」とまとめて読む
            label: '${p.title}、${formatDateWithRelative(l, p.date, today)}',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.title,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: on,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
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
                      formatDate(l, p.date),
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
          );

    return Material(
      key: const Key('home.hero'),
      color: scheme.primaryContainer,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const Key('home.nextPlan'),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.homeNextPlanHeading,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: soft,
                          ),
                        ),
                        const SizedBox(height: 6),
                        outing,
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: soft),
                ],
              ),
            ),
          ),
          // 付き合った日を入れていなくて、近い記念日もなければ、下の段は出さない
          if (anniversary != null || special != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Route(color: on.withValues(alpha: 0.55)),
                  const SizedBox(height: 14),
                  if (anniversary case final a?)
                    line(Icons.flag_outlined, a, null),
                  if (special case final s?) ...[
                    if (anniversary != null) const SizedBox(height: 6),
                    line(
                      Icons.cake_outlined,
                      s,
                      const Key('home.nextSpecialDay'),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
