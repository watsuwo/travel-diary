import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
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
import 'theme.dart';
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

    final partnerName =
        pair.names[pair.partnerOf(data.uid)] ?? l.placePartnerFallback;
    return Scaffold(
      appBar: AppBar(
        title: const _HomeTitle(),
        actions: [_settingsButton(context)],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _DaysHero(
            days: daysTogether(pair.startedOn, today),
            anniversary: l.homeNextAnniversary(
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
          ),
          _SectionHeading(l.homeNextPlanHeading),
          _NextPlanCard(
            plan: next,
            today: today,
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
            _PartnerNewsCard(partner: partnerName, items: news, today: today),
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
    return Column(
      key: const Key('home.partnerNews'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeading(l.homePartnerNewsTitle(partner)),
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

/// ホームの見出し。てくてくの印とアプリの名前。
class _HomeTitle extends StatelessWidget {
  const _HomeTitle();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const ExcludeSemantics(child: AppMark(size: 30)),
      const SizedBox(width: 10),
      Text(context.l10n.appTitle),
    ],
  );
}

/// アプリのアイコン「てくてく」と同じ図柄 (テラコッタの地に、四角い点の道と、からしのピン)。
/// 元の図柄は assets/icon/icon.svg (100 x 100)。
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _AppMarkPainter());
}

class _AppMarkPainter extends CustomPainter {
  const _AppMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 100;
    canvas.scale(k);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 100, 100),
        const Radius.circular(24),
      ),
      Paint()..color = AppTheme.terracotta,
    );
    // 道: assets/icon/icon.svg と同じく (30,80)→(46,80)→(46,56)→(66,56)→(66,52) に 8 おきの四角い点。
    // 小さく出すので、点はアイコン (4) より大きくする
    final paper = Paint()..color = const Color(0xFFFBF8F1);
    const points = [
      Offset(30, 80),
      Offset(38, 80),
      Offset(46, 80),
      Offset(46, 72),
      Offset(46, 64),
      Offset(46, 56),
      Offset(54, 56),
      Offset(62, 56),
      Offset(66, 52),
    ];
    for (final p in points) {
      canvas.drawRect(Rect.fromCenter(center: p, width: 6, height: 6), paper);
    }
    // 出発点の四角
    canvas.drawRect(const Rect.fromLTWH(16, 76, 8, 8), paper);
    // ピン: 先が (66,50)、上は半径 14 の円
    final pin = Path()
      ..moveTo(66, 50)
      ..lineTo(54, 27)
      ..arcToPoint(
        const Offset(78, 27),
        radius: const Radius.circular(14),
        largeArc: true,
      )
      ..close();
    canvas.drawPath(pin, Paint()..color = const Color(0xFFD9A441));
    canvas.drawCircle(
      const Offset(66, 20),
      5,
      Paint()..color = AppTheme.terracotta,
    );
  }

  @override
  bool shouldRepaint(_AppMarkPainter oldDelegate) => false;
}

/// ホームの節の見出し。
class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// 付き合って◯日目。アイコンと同じテラコッタの地に、四角い点の道で次の記念日へつなぐ。
class _DaysHero extends StatelessWidget {
  const _DaysHero({
    required this.days,
    required this.anniversary,
    this.special,
  });

  final int days;
  final String anniversary;
  final String? special;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final on = theme.colorScheme.onPrimary;
    final label = l.homeDaysTogether(days);
    // 「594日目」の数字だけを大きくする (英語などでも数字の部分を探して大きくする)
    final number = RegExp(r'\d[\d,]*').firstMatch(label);
    final big = theme.textTheme.displayLarge?.copyWith(
      color: on,
      fontWeight: FontWeight.w700,
      height: 1.05,
      letterSpacing: -1,
    );
    final unit = theme.textTheme.titleLarge?.copyWith(
      color: on,
      fontWeight: FontWeight.w700,
    );
    Widget line(IconData icon, String text, Key? key) => Row(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: theme.colorScheme.tertiary),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.homeTogether,
            style: theme.textTheme.titleSmall?.copyWith(
              color: on.withValues(alpha: 0.85),
            ),
          ),
          Text.rich(
            key: const Key('home.days'),
            number == null
                ? TextSpan(text: label, style: unit)
                : TextSpan(
                    children: [
                      TextSpan(
                        text: label.substring(0, number.start),
                        style: unit,
                      ),
                      TextSpan(text: number.group(0), style: big),
                      TextSpan(text: label.substring(number.end), style: unit),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          _Route(color: on.withValues(alpha: 0.55)),
          const SizedBox(height: 14),
          line(Icons.flag_outlined, anniversary, null),
          if (special case final s?) ...[
            const SizedBox(height: 6),
            line(Icons.cake_outlined, s, const Key('home.nextSpecialDay')),
          ],
        ],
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

/// 次のおでかけ。日付をめくりカレンダーのように左に大きく出す。未定なら行きたい場所へ誘う。
class _NextPlanCard extends StatelessWidget {
  const _NextPlanCard({
    required this.plan,
    required this.today,
    required this.onTap,
  });

  final Plan? plan;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final p = plan;
    if (p == null) {
      return Card(
        child: ListTile(
          key: const Key('home.nextPlan'),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 6,
          ),
          leading: Icon(Icons.event_available_outlined, color: scheme.primary),
          title: Text(l.homeNoNextPlan),
          subtitle: Text(l.homeNoNextPlanHint),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
    }
    final locale = l.localeName;
    return Card(
      clipBehavior: Clip.antiAlias,
      // 読み上げは「タイトル、5月4日(土)・あと3日」とまとめて読む
      child: Semantics(
        button: true,
        label: '${p.title}、${formatDateWithRelative(l, p.date, today)}',
        excludeSemantics: true,
        child: InkWell(
          key: const Key('home.nextPlan'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 64,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text(
                        DateFormat.MMM(locale).format(p.date),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                      Text(
                        DateFormat.d(locale).format(p.date).replaceAll('日', ''),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        DateFormat.E(locale).format(p.date),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatRelative(l, p.date, today),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
