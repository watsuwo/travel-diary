import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/ids.dart';
import '../domain/models.dart';
import '../domain/partner_news.dart';
import '../domain/photo_key.dart';
import '../domain/planning.dart';
import '../data/hint_store.dart';
import '../data/share_files.dart';
import '../domain/home_view.dart';
import '../state/app_controller.dart';
import '../state/photo_activity.dart';
import '../state/home.dart';
import '../state/notification_controller.dart';
import 'birthday_pick.dart';
import 'format.dart';
import 'home_hero.dart';
import 'icon_tile.dart';
import 'l10n.dart';
import 'memory_photo_actions.dart';
import 'make_memory_screen.dart';
import 'memory_detail_screen.dart';
import 'memory_photo.dart';
import 'place_detail_screen.dart';
import 'question_screen.dart';
import 'section_heading.dart';
import 'theme.dart';
import 'ticket.dart';
import 'unpair_screen.dart';
import 'app_mark.dart';
import 'events_section.dart';
import 'pull_to_refresh.dart';

/// 02 ホーム (docs/DESIGN.md「02 ホーム: 見た目」)。いちばん上はおでかけの状態で主役を変え (次のおでかけは切符)、
/// その下に今日の質問 (答えるまで)・これから・やること・相手の新着・あの日のこと。
/// どの節もカードにのせず、地の上に見出しと細い線で並べる (面にのせるのは、予定がないときの上の面と招待だけ)。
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
    final view = watchHomeView(ref);
    final hints = ref.read(dismissedHintsProvider.notifier);
    final next = view.next;
    final justWent = view.justWent;
    final nextIsToday = view.nextIsToday;
    UpcomingItem item(HomeUpcoming u) => switch (u) {
      UpcomingPlan(:final plan) => (
        key: Key('home.upcoming.${plan.id}'),
        title: [?plan.startTime, plan.title].join('  '),
        date: plan.date,
        kind: null,
        // 個人の予定は、だれの予定かを添える (07 個人の予定)
        note: switch ([
          ?personalPlanLabel(l, data, plan),
          if (plan.multiDay) l.planUntil(formatDate(l, plan.lastDay)),
        ]) {
          [] => null,
          final parts => parts.join(l.listSeparator),
        },
        planId: plan.id,
        icon: plan.personal
            ? Icons.person_outline
            : switch (plan.placeIds.firstOrNull) {
                final id? => placeTagIcon(data.placeById(id)?.tag),
                null => Icons.event_outlined,
              },
        special: false,
        personal: plan.personal,
      ),
      UpcomingAnniversary(:final anniversary) => (
        key: const Key('home.nextAnniversary'),
        title: anniversaryLabel(l, anniversary),
        date: anniversary.date,
        kind: l.calendarLegendSpecial,
        note: null,
        planId: null,
        icon: Icons.flag_outlined,
        special: true,
        personal: false,
      ),
      UpcomingSpecialDay(:final day, :final date) => (
        key: const Key('home.nextSpecialDay'),
        title: specialDayLabel(l, day, date),
        date: date,
        kind: day.kind == SpecialDayKind.birthday
            ? l.calendarBirthday
            : l.calendarLegendSpecial,
        note: null,
        planId: null,
        icon: day.kind == SpecialDayKind.birthday
            ? Icons.cake_outlined
            : Icons.flag_outlined,
        special: true,
        personal: false,
      ),
    };
    final todayItems = [for (final u in view.today) item(u)];
    final futureItems = [for (final u in view.later) item(u)];
    final todayCard = UpcomingCard(
      key: const Key('home.today'),
      title: l.calendarToday,
      items: todayItems,
      // 今日の節は、どの行も今日なので、あと何日を出さない
      countdown: false,
    );
    final forPhotos = [?view.addPhotos];
    final lookBack = view.lookBack;
    final ofTheDay = view.ofTheDay;
    final news = view.news;
    final question = view.question;
    final askMe = view.askMe;
    final showBirthdayPrompt = view.showBirthdayPrompt;
    ref.watch(notificationsProvider); // 許可・閉じたことが変わったら出し直す
    final showNotificationPrompt = ref
        .read(notificationsProvider.notifier)
        .shouldShowPrompt(pairComplete: pair.isComplete);

    final partnerName =
        pair.names[pair.partnerOf(data.uid)] ?? l.placePartnerFallback;
    final date = justWent?.date ?? next?.date;
    final leadingToday = todayItems.isNotEmpty && !nextIsToday;
    final showHeader = hasRoomForHeader(context);
    final showDate = showHeader && date != null && !leadingToday;
    final content = <Widget>[
      if (todayItems.isNotEmpty && !nextIsToday) ...[
        todayCard,
        const SizedBox(height: 16),
      ],
      HomeHero(
        next: next,
        justWent: justWent,
        dateInHeader: showDate,
        suggestionInHeader: showHeader && !leadingToday && date == null,
      ),
      if (todayItems.isNotEmpty && nextIsToday) todayCard,
      // 相手がまだいなければ、招待がいちばん大事なので、すぐ下に置く
      if (!pair.isComplete) _InviteCard(pair: pair),
      // イベントは、次のおでかけのすぐ下 (都道府県を選んでいれば 3 件まで)
      const EventsHomeSection(),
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
          for (final plan in view.makeMemory)
            _TodoRow(
              key: Key('home.makeMemory.${plan.id}'),
              icon: Icons.add_a_photo_outlined,
              doLabel: l.homeMakeMemoryDo,
              title: l.homeMakeMemoryPrompt(plan.title),
              subtitle: [formatPlanDates(l, plan), ?plan.startTime].join(' '),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MakeMemoryScreen(fromPlan: plan),
                ),
              ),
              // 中止になった・行かなかった予定は、押すともう聞かない
              action: (
                key: Key('home.skipMemory.${plan.id}'),
                label: l.homeMakeMemorySkip,
                onPressed: () => ref
                    .read(appControllerProvider.notifier)
                    .setPlanSkipped(plan.id),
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
              // 写真を準備しているあいだは、行の印を回す
              busy:
                  ref.watch(
                    photoActivityProvider.select((a) => a[m.id]?.kind),
                  ) ==
                  PhotoActivityKind.preparing,
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                final l = context.l10n;
                final added = await addPhotosToMemory(context, ref, m.id);
                if (added == 0) return;
                await hints.dismiss(addPhotosHint(m.id));
                // 行は消えるので、どこに足したかと、送っている様子を見に行く入口を出す
                messenger
                  ..removeCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      key: Key('home.photosAdded.${m.id}'),
                      content: Text(l.memoryPhotosAdded(m.title, added)),
                      action: SnackBarAction(
                        label: l.memoryPhotosAddedView,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MemoryDetailScreen(memoryId: m.id),
                          ),
                        ),
                      ),
                    ),
                  );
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
              onTap: ref.read(notificationsProvider.notifier).requestPermission,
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
      if (question != null && askMe && view.hasAnswered)
        const Align(
          alignment: Alignment.centerRight,
          child: QuestionHistoryButton(),
        ),
      if (news.isNotEmpty)
        _PartnerNewsCard(partner: partnerName, items: news, today: today),
      // 懐かしむ: 写真を添えて、眺めるものとして並べる
      if (lookBack.isNotEmpty || ofTheDay != null) ...[
        SectionHeading(l.homeMemoriesTitle, padding: _headingPadding),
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
      // 今日の質問は、答えたあと (相手を待つ・お互いの答え) は急がないので、いちばん下に置く
      if (question != null && !askMe) QuestionCard(today: question),
      // 用意した質問を全部答え終えたら、カードの代わりに「これまでの質問」だけを置く
      if (question == null && pair.isComplete && view.hasAnswered)
        const Align(
          alignment: Alignment.centerRight,
          child: QuestionHistoryButton(),
        ),
    ];
    return Scaffold(
      body: PullToRefresh(
        onDark: showHeader,
        child: ListView(
          physics: refreshPhysics,
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (showHeader)
              WavePanel(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 18, 4),
                    child: Column(
                      children: [
                        Text(
                          l.appTitle,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: Colors.white),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: showDate
                                    ? ExcludeSemantics(
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 12,
                                          ),
                                          child: TicketDate(
                                            date,
                                            size: 50,
                                            highlight: true,
                                          ),
                                        ),
                                      )
                                    : Text(
                                        leadingToday
                                            ? formatDate(l, today)
                                            : l.homeSuggestHeading,
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall
                                            ?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                              ),
                            ),
                            WalkingPair(
                              justWent != null
                                  ? PairPose.camera
                                  : next != null || leadingToday
                                  ? PairPose.walk
                                  : PairPose.map,
                              width: (MediaQuery.sizeOf(context).width * .32)
                                  .clamp(76.0, 136.0),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            SizedBox(height: showHeader ? 10 : 4),
            for (final item in content)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: item,
              ),
          ],
        ),
      ),
    );
  }
}

/// ホームの節の見出し。行は地の上に左をそろえて並べるので、見出しも左の余白なしにする。
const _headingPadding = EdgeInsets.fromLTRB(0, 24, 0, 4);

/// 行の左の写真 (なければアイコン)。写真は角の丸み 6。アイコンは色の面にのせず、細い線の枠に入れる。
class _Thumb extends StatelessWidget {
  const _Thumb({required this.size, required this.photo, required this.icon});

  final double size;
  final String? photo;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final photo = this.photo;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radius),
      child: SizedBox.square(
        dimension: size,
        child: photo != null
            ? MemoryPhoto(photo)
            : DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: scheme.outlineVariant),
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                ),
                child: Icon(icon, color: scheme.onSurfaceVariant),
              ),
      ),
    );
  }
}

/// 相手が最近保存した場所・残した思い出 (7 日以内、3 つまで)。押すとその詳細を開く。
/// カードにのせず、地の上に細い線で区切って並べる。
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
        SectionHeading(
          l.homePartnerNewsTitle(partner),
          padding: _headingPadding,
        ),
        for (final it in items) ...[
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
          const Divider(height: 1),
        ],
      ],
    );
  }
}

/// やることのまとまり。見出しと、同じ形の行を地の上に細い線で区切って並べる。行がなければ何も出さない。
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
        SectionHeading(title, padding: _headingPadding),
        for (final row in rows) ...[row, const Divider(height: 1)],
      ],
    );
  }
}

/// やることの 1 行。左にアイコン (丸の面なし)、題と短い説明、その下に主な操作 (青緑の線のボタン) と、
/// 「あとで」などの文字ボタン。行のどこを押しても主な操作になる。操作のボタンがあることで、読むだけの新着の行と見分ける。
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
    this.busy = false,
  });

  final IconData icon;

  /// 押したあと、時間のかかる処理をしているあいだ (印を回す)。
  final bool busy;
  final String title;
  final String? subtitle;

  /// 主な操作のボタンの文字 (「思い出にする」「写真を足す」「オンにする」「登録」)。
  final String doLabel;
  final VoidCallback onTap;

  /// 主な操作のボタンの key。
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
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 頭のアイコンは、ほかの一覧と同じ角丸の四角。写真を読み込んでいるあいだは、四角の中で回す
            busy
                ? Container(
                    width: 36,
                    height: 36,
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(AppTheme.radius),
                    ),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  )
                : IconTile(icon: icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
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
                  const SizedBox(height: 8),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      // 行がいくつも並ぶので、ボタンは細い線で軽くする (名前を先に読めるように)
                      OutlinedButton(
                        key: tapKey,
                        onPressed: onTap,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          side: BorderSide(color: scheme.outline),
                        ),
                        child: Text(doLabel),
                      ),
                      if (action case final a?)
                        TextButton(
                          key: a.key,
                          onPressed: a.onPressed,
                          style: TextButton.styleFrom(
                            foregroundColor: scheme.onSurfaceVariant,
                            minimumSize: const Size(0, 44),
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

/// 相手の新着の 1 行。左に写真 (思い出に写真があれば。なければ種類のアイコン)、題と説明、右に「›」。
/// やることの行と違い、操作のボタンは付けない (読むもの。押すと詳細)。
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
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            _Thumb(
              size: 52,
              photo: item.photo,
              icon: switch (item.kind) {
                NewsKind.place => placeTagIcon(item.tag),
                NewsKind.memory => Icons.photo_outlined,
              },
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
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

/// 懐かしむ思い出の 1 行。左に写真 (なければアイコン)、何前の今日かと名前と日付。押すと思い出を開く。
/// カードにのせず、地の上に細い線で区切る。
class _LookBackCard extends StatelessWidget {
  const _LookBackCard({super.key, required this.memory, required this.label});

  final Memory memory;
  final String label;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => MemoryDetailScreen(memoryId: memory.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                _Thumb(
                  size: 72,
                  photo: memory.photos.firstOrNull,
                  icon: Icons.history,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        memory.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                        ),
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
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
      ],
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
    // 相手が入れるもの (招待コード + 写真の鍵)。コピーもメッセージもこれを使う。
    // カードの上には鍵を出さないので、見えている 10 文字だけを選んでコピーさせない
    final token = photoKey == null
        ? formatInviteCode(pair.inviteCode)
        : formatInviteToken(pair.inviteCode, photoKey);
    final message = l.inviteMessage(token);
    Future<void> copyCode() async {
      await Clipboard.setData(ClipboardData(text: token));
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.inviteCopied)));
      }
    }

    // 切符はおでかけだけに使うので、招待は細い線の面 (カードのテーマ) にのせる
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.inviteTitle, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            // 押すとコピーする (選んでコピーすると鍵の入らない 10 文字だけになるので、選ばせない)
            Semantics(
              button: !expired,
              hint: expired ? null : l.inviteCopy,
              child: InkWell(
                onTap: expired ? null : copyCode,
                borderRadius: BorderRadius.circular(4),
                child: Text(
                  formatInviteCode(pair.inviteCode),
                  key: const Key('home.inviteCode'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4,
                    decoration: expired ? TextDecoration.lineThrough : null,
                  ),
                ),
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
                runSpacing: 8,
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
                  // 招待コードだけ (鍵つき) をコピーする。前はメッセージ全体をコピーしていた
                  OutlinedButton.icon(
                    key: const Key('home.inviteCopy'),
                    icon: const Icon(Icons.copy),
                    label: Text(l.inviteCopy),
                    onPressed: copyCode,
                  ),
                  // LINE を使っていない相手には、ほかのアプリ (メッセージ・メールなど) で送る
                  Builder(
                    builder: (button) => OutlinedButton.icon(
                      key: const Key('home.inviteShare'),
                      icon: const Icon(Icons.ios_share),
                      label: Text(l.inviteShare),
                      onPressed: () {
                        final box = button.findRenderObject() as RenderBox?;
                        ref.read(shareTextProvider)(
                          message,
                          box == null
                              ? null
                              : box.localToGlobal(Offset.zero) & box.size,
                        );
                      },
                    ),
                  ),
                ],
              ),
            if (photoKey != null && !expired) ...[
              const SizedBox(height: 8),
              Text(
                l.invitePhotoKeyNote,
                key: const Key('home.invitePhotoKeyNote'),
                style: small,
              ),
            ],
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
