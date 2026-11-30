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
import 'memory_photo.dart';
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
          // 相手がまだいなければ、招待がいちばん大事なので、すぐ下に置く
          if (!pair.isComplete) _InviteCard(pair: pair),
          // 週末の案は、次のおでかけのすぐ下 (今週末がもう決まっていれば出さない)
          const WeekendHomeCard(),
          // やること: 自分が手を動かすものを、同じ形の行で 1 つのカードにまとめる
          // (答える・思い出にする・写真を足す・通知・誕生日・使い方)。急ぐものから並べる
          _TodoGroup(
            title: l.homeTodoTitle,
            rows: [
              if (question != null && askMe)
                KeyedSubtree(
                  key: const Key('home.question'),
                  child: _TodoRow(
                    tapKey: const Key('question.answer'),
                    icon: Icons.chat_bubble_outline,
                    title: l.question(question.question.id),
                    subtitle: question.stage == QuestionStage.partnerAnswered
                        ? l.questionPartnerAnswered(partnerName)
                        : l.questionTodayTitle,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            AnswerScreen(question: question.question),
                      ),
                    ),
                  ),
                ),
              for (final plan in awaiting.take(3))
                _TodoRow(
                  key: Key('home.makeMemory.${plan.id}'),
                  icon: Icons.photo_camera_outlined,
                  title: l.homeMakeMemoryPrompt(plan.title),
                  subtitle: formatDate(l, plan.date),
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
                  title: l.homeBirthdayPromptTitle,
                  subtitle: l.homeBirthdayPromptBody,
                  onTap: () => showSpecialDaySheet(
                    context,
                    kind: SpecialDayKind.birthday,
                  ),
                  action: (
                    key: const Key('home.birthdayPrompt.later'),
                    label: l.homeBirthdayPromptLater,
                    onPressed: () => hints.dismiss(birthdayPromptHint),
                  ),
                ),
              // はじめての人への短い案内。閉じたら、もう出さない (詳しくは設定の「使い方」)
              if (showWelcome)
                _TodoRow(
                  key: const Key('home.welcome'),
                  tapKey: const Key('home.welcome.more'),
                  icon: Icons.lightbulb_outline,
                  title: l.homeWelcomeMore,
                  subtitle: l.homeWelcomeShare,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const HowToScreen(),
                    ),
                  ),
                  action: (
                    key: const Key('home.welcome.close'),
                    label: l.homeWelcomeClose,
                    onPressed: () => hints.dismiss(welcomeHint),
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
                if (i > 0) const Divider(height: 1, indent: 68),
                // やることの行と同じ形にそろえる
                _TodoRow(
                  key: Key('home.partnerNews.${it.id}'),
                  icon: switch (it.kind) {
                    NewsKind.place => Icons.place_outlined,
                    NewsKind.memory => Icons.photo_outlined,
                  },
                  title: it.title,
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

/// はじめての人への案内 (ホームのいちばん上)。
const welcomeHint = 'welcome';

/// 「行かなかった」を押した予定 (もう「思い出にする？」を出さない)。
String skipMemoryHint(String planId) => 'skipMemory.$planId';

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

/// やることの 1 行。左に丸いアイコン、題と短い説明。行を押すと主な操作、右の文字ボタンで「あとで」などの操作。
class _TodoRow extends StatelessWidget {
  const _TodoRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.action,
    this.tapKey,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  /// 行を押す操作の key。
  final Key? tapKey;

  /// 右の文字ボタン (「行かなかった」「閉じる」「あとで」)。なければ「›」。
  final ({Key key, String label, VoidCallback onPressed})? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      key: tapKey,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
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
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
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
                ],
              ),
            ),
            if (action case final a?)
              TextButton(
                key: a.key,
                onPressed: a.onPressed,
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onSurfaceVariant,
                ),
                child: Text(a.label),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.chevron_right,
                  color: scheme.onSurfaceVariant,
                ),
              ),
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
