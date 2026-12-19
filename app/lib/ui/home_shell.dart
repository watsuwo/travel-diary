import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/notification_service.dart';
import '../data/share_receiver.dart';
import '../domain/notification_route.dart';
import '../domain/questions.dart';
import '../domain/records.dart';
import '../state/app_controller.dart';
import '../state/home_navigation.dart';
import '../state/calendar_sync_controller.dart';
import '../state/plan_sync_controller.dart';
import '../state/notification_controller.dart';

import 'calendar_tab.dart';
import 'events_screen.dart';
import 'home_tab.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_detail_screen.dart';
import 'memories_tab.dart';
import 'place_detail_screen.dart';
import 'plan_detail_screen.dart';
import 'question_screen.dart';
import 'record_tab.dart';
import 'places_tab.dart';
import 'save_place_sheet.dart';
import 'settings_screen.dart';
import 'app_mark.dart';

/// 下部タブ (ホーム・カレンダー・行きたい・アルバム・記録・設定)。
/// 追加ボタンはタブの中ではなくここに置く。通知 (SnackBar) はいちばん外の Scaffold に出るので、
/// タブの中に置くと通知がボタンに重なって押せなくなる。
/// ペアを解除したあとは、30 日後に消えるので、新しく足すボタンは出さない (見ることはできる)。
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends ConsumerState<HomeShell> {
  static List<({String label, IconData icon, IconData selected})> _tabs(
    AppLocalizations l,
  ) => [
    (label: l.tabHome, icon: Icons.home_outlined, selected: Icons.home),
    (
      label: l.tabCalendar,
      icon: Icons.calendar_month_outlined,
      selected: Icons.calendar_month,
    ),
    (label: l.tabPlaces, icon: Icons.favorite_border, selected: Icons.favorite),
    (
      label: l.tabMemories,
      icon: Icons.photo_library_outlined,
      selected: Icons.photo_library,
    ),
    (label: l.tabRecord, icon: Icons.map_outlined, selected: Icons.map),
    (
      label: l.settingsTitle,
      icon: Icons.settings_outlined,
      selected: Icons.settings,
    ),
  ];

  final _calendar = GlobalKey<CalendarTabState>();
  final _record = GlobalKey<RecordTabState>();
  var _index = 0;
  StreamSubscription<String>? _shared;
  StreamSubscription<String>? _opened;

  /// アプリに戻ってきたとき、端末カレンダーを読み直す (予定が増えているかもしれない)。
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    // 端末カレンダーの読み取りがオンなら、開いたときに「予定あり」の日を作り直す
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(calendarSyncProvider.notifier).sync();
      // 予定の同期がオンなら、選んだカレンダーの予定を写す
      ref.read(planSyncProvider.notifier).sync();
      // 前に上げられなかった写真 (圏外・アプリを閉じた・鍵がなかった) を上げ直す
      unawaited(ref.read(photoStoreProvider).retryUploads());
      // 通知の許可を読み、この端末と設定をサーバーに登録する (通知の文は端末の言語で作る)
      ref
          .read(notificationsProvider.notifier)
          .start(lang: Localizations.localeOf(context).languageCode);
    });
    // 押された通知の画面を開く
    _opened = ref
        .read(notificationServiceProvider)
        .openedRoutes
        .listen((r) => openRoute(NotificationRoute.parse(r)));
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.read(calendarSyncProvider.notifier).sync();
        ref.read(planSyncProvider.notifier).sync();
        unawaited(ref.read(photoStoreProvider).retryUploads());
      },
    );
    // 共有シートで届いたら、「行きたい」タブにして保存シートを開く。
    // ペアを解除したあとは新しく足せないので、受け取っても開かない
    _shared = ref.read(sharedTextsProvider)().listen((text) {
      final unpaired =
          ref.read(appControllerProvider).value?.pair?.isUnpaired ?? false;
      if (!mounted || unpaired) return;
      select(2);
      showSavePlaceSheet(context, sharedText: text);
    });
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _shared?.cancel();
    _opened?.cancel();
    super.dispose();
  }

  /// 押された通知の画面を開く。開く前に、ほかの画面を閉じて下部タブに戻る。
  /// 消えていた (相手が消した) 場所・思い出・予定は、それぞれの画面が「削除されました」と出す。
  void openRoute(NotificationRoute route) {
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    void push(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    switch (route) {
      case HomeRoute():
        select(0);
      case PlacesRoute():
        select(2);
      case PlaceRoute(:final placeId):
        select(2);
        push(PlaceDetailScreen(placeId: placeId));
      case CalendarRoute(:final day):
        showOnCalendar(day);
      case MemoryRoute(:final memoryId):
        select(3);
        push(MemoryDetailScreen(memoryId: memoryId));
      case PlanRoute(:final planId):
        select(1);
        push(PlanDetailScreen(planId: planId));
      case EventsRoute():
        select(0);
        push(const EventsScreen());
      case AnswerRoute():
        select(0);
        final data = ref.read(appControllerProvider).value;
        final today = data == null
            ? null
            : todayQuestion(data, ref.read(clockProvider)());
        // まだ答えていなければ答える画面。答えていれば (通知のあとで答えた)、これまでの質問
        switch (today?.stage) {
          case QuestionStage.open || QuestionStage.partnerAnswered:
            push(AnswerScreen(question: today!.question));
          case QuestionStage.revealed:
            push(const QuestionHistoryScreen());
          case QuestionStage.waitingPartner || null:
            break;
        }
      case QuestionsRoute():
        select(0);
        push(const QuestionHistoryScreen());
    }
  }

  /// ほかの画面からタブを切り替える (ホームの「行きたい場所を見る」など)。
  void select(int index) => setState(() => _index = index);

  /// 記録のタブにして、その年を出す (ホームの年の記録から)。
  void showRecord(int? year) {
    select(HomeTabs.record);
    _record.currentState?.show(year);
  }

  /// カレンダーのタブにして、その日を選ぶ (ホームの次のおでかけから)。
  void showOnCalendar(DateTime day) {
    select(1);
    _calendar.currentState?.show(day);
  }

  Widget? _fab(BuildContext context) => switch (_index) {
    // 右下の追加ボタンは、どのタブも「＋ 文字」の形にそろえる (docs/DESIGN.md「追加ボタン」)
    1 => FloatingActionButton.extended(
      key: const Key('calendar.add'),
      // タブを切り替えた直後に画面を開くと (通知を押したときなど)、切り替わりの途中で古いボタンと新しいボタンが
      // 同時にあり、同じ名札 (Hero のタグ) だと例外になる。タブごとに分ける
      heroTag: 'fab.calendar',
      tooltip: context.l10n.addPlanTooltip,
      onPressed: () => _calendar.currentState?.addPlan(),
      icon: const Icon(Icons.add),
      label: Text(context.l10n.commonAdd),
    ),
    2 => FloatingActionButton.extended(
      key: const Key('places.add'),
      heroTag: 'fab.places',
      icon: const Icon(Icons.add),
      label: Text(context.l10n.savePlaceButton),
      onPressed: () => showSavePlaceSheet(context),
    ),
    3 => FloatingActionButton.extended(
      key: const Key('memories.add'),
      heroTag: 'fab.memories',
      tooltip: context.l10n.addMemoryTooltip,
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const MakeMemoryScreen())),
      icon: const Icon(Icons.add),
      label: Text(context.l10n.commonAdd),
    ),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    // ほかの画面からの頼みごと (state/home_navigation.dart)
    ref.listen(homeRequestProvider, (_, request) {
      if (request == null) return;
      ref.read(homeRequestProvider.notifier).clear();
      switch (request) {
        case SelectTab(:final index):
          select(index);
        case ShowDay(:final day):
          showOnCalendar(day);
        case ShowRecord(:final year):
          showRecord(year);
      }
    });
    final data = ref.watch(appControllerProvider).value;
    final unpaired = data?.pair?.isUnpaired ?? false;
    // 初回だけは EmptyGuide の説明直下で追加する。検索結果の件数には依存しない。
    final emptyGuide = switch (_index) {
      HomeTabs.places => data?.places.isEmpty ?? true,
      HomeTabs.memories => data?.memories.isEmpty ?? true,
      HomeTabs.record =>
        data == null ||
            outings(
              memories: data.memories,
              plans: data.plans,
              places: data.places,
              today: ref.read(clockProvider)(),
            ).isEmpty,
      _ => false,
    };
    final tabs = _tabs(context.l10n);
    final tab = tabs[_index];
    final showHeader = !unpaired && hasRoomForHeader(context);
    return Scaffold(
      appBar: !showHeader
          ? null
          : _index == 0
          // 状態バーの下にスクロール中の文字が透けないようにする。
          ? AppBar(toolbarHeight: 0, automaticallyImplyLeading: false)
          : MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : _TabHeader(
              icon: tab.icon,
              label: tab.label,
              pose: switch (_index) {
                1 => PairPose.flag,
                2 when !emptyGuide => PairPose.search,
                3 when !emptyGuide => PairPose.camera,
                HomeTabs.record when !emptyGuide => PairPose.map,
                HomeTabs.settings => PairPose.walk,
                _ => null,
              },
            ),
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _index,
          children: [
            for (final (index, tab) in <Widget>[
              const HomeTab(),
              CalendarTab(key: _calendar),
              const PlacesTab(),
              const MemoriesTab(),
              RecordTab(key: _record),
              const SettingsScreen(),
            ].indexed)
              TickerMode(enabled: _index == index, child: tab),
          ],
        ),
      ),
      floatingActionButton: unpaired || emptyGuide ? null : _fab(context),
      // 下のタブはカードと同じ地にして、上に細い線を引き、画面の地と分ける
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: _FitTabLabels(
          labels: [for (final t in tabs) t.label],
          child: NavigationBar(
            selectedIndex: _index,
            // タブを替えたら、前のタブの知らせ (「予定に入れました」など) は閉じる (別のタブの話に見えないように)。
            // 出ている 1 つだけでなく、順番を待っている知らせも消す (「元に戻す」付きの知らせは自分では閉じないので、
            // 残すと別のタブで出てくる)
            onDestinationSelected: (i) {
              if (i != _index) {
                ScaffoldMessenger.of(context).clearSnackBars();
              }
              select(i);
            },
            destinations: [
              for (final t in tabs)
                NavigationDestination(
                  icon: Icon(t.icon),
                  selectedIcon: Icon(t.selected),
                  label: t.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 下のタブのラベルを 1 行に収める。文字の大きさの設定では大きくせず (iOS の標準のタブバーと同じ)、
/// タブが 6 つで幅が足りないとき (小さい画面・英語) は、いちばん長いラベルが入るまで全部を同じだけ縮める
/// (縮めないと「カレンダ / ー」と折れる)。
class _FitTabLabels extends StatelessWidget {
  const _FitTabLabels({required this.labels, required this.child});

  final List<String> labels;
  final Widget child;

  /// ラベルの左右に空ける分 (NavigationBar の中の余白と、隣との間)。
  static const _margin = 12.0;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).navigationBarTheme.labelTextStyle
        ?.resolve({WidgetState.selected});
    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = constraints.maxWidth / labels.length - _margin;
        var widest = 0.0;
        for (final label in labels) {
          final painter = TextPainter(
            text: TextSpan(text: label, style: style),
            textDirection: Directionality.of(context),
            maxLines: 1,
          )..layout();
          widest = math.max(widest, painter.width);
          painter.dispose();
        }
        final scale = widest <= slot ? 1.0 : slot / widest;
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child,
        );
      },
    );
  }
}

class _TabHeader extends StatelessWidget implements PreferredSizeWidget {
  const _TabHeader({
    required this.icon,
    required this.label,
    required this.pose,
  });
  final IconData icon;
  final String label;
  final PairPose? pose;

  @override
  Size get preferredSize => const Size.fromHeight(TabHeading.height);

  @override
  Widget build(BuildContext context) => WavePanel(
    child: SafeArea(
      bottom: false,
      child: TabHeading(icon: icon, label: label, pose: pose),
    ),
  );
}
