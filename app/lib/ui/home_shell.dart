import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/notification_service.dart';
import '../data/share_receiver.dart';
import '../domain/notification_route.dart';
import '../state/app_controller.dart';
import '../state/calendar_sync_controller.dart';
import '../state/notification_controller.dart';
import '../state/weekend_controller.dart';

import 'calendar_tab.dart';
import 'home_tab.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_detail_screen.dart';
import 'memories_tab.dart';
import 'place_detail_screen.dart';
import 'places_tab.dart';
import 'save_place_sheet.dart';
import 'settings_screen.dart';
import 'weekend_screen.dart';

/// ほかの画面から、カレンダーのタブでその日を開くよう頼む (場所の詳しい画面の「予定を見る」)。
/// 押された画面は下部タブの上に積んだ別の画面なので、HomeShell をたどれない。ここを通して頼む。
final calendarDayRequestProvider =
    NotifierProvider<CalendarDayRequest, DateTime?>(CalendarDayRequest.new);

class CalendarDayRequest extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void show(DateTime day) => state = day;

  void clear() => state = null;
}

/// 下部タブ (ホーム・カレンダー・行きたい・思い出・設定)。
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
    (
      label: l.settingsTitle,
      icon: Icons.settings_outlined,
      selected: Icons.settings,
    ),
  ];

  final _calendar = GlobalKey<CalendarTabState>();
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
        unawaited(ref.read(photoStoreProvider).retryUploads());
        // 週が変わっているかもしれないので、今週末の案を読み直す
        ref.invalidate(weekendProvider);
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
      case MakeMemoryRoute(:final planId):
        final plan = ref
            .read(appControllerProvider)
            .value
            ?.plans
            .where((p) => p.id == planId)
            .firstOrNull;
        select(0);
        if (plan != null) push(MakeMemoryScreen(fromPlan: plan));
      case WeekendRoute():
        select(0);
        push(const WeekendScreen());
    }
  }

  /// ほかの画面からタブを切り替える (ホームの「行きたい場所を見る」など)。
  void select(int index) => setState(() => _index = index);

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
    ref.listen(calendarDayRequestProvider, (_, day) {
      if (day == null) return;
      ref.read(calendarDayRequestProvider.notifier).clear();
      showOnCalendar(day);
    });
    final unpaired =
        ref.watch(appControllerProvider).value?.pair?.isUnpaired ?? false;
    return Scaffold(
      // 画面の上の見出し (AppBar) は置かない。上の余白は、ここで状態バーの分だけ空ける
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _index,
          children: [
            const HomeTab(),
            CalendarTab(key: _calendar),
            const PlacesTab(),
            const MemoriesTab(),
            const SettingsScreen(),
          ],
        ),
      ),
      floatingActionButton: unpaired ? null : _fab(context),
      // 下のタブは白い地にして、上に細い線を引き、画面の地 (生成り) と分ける
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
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
            for (final t in _tabs(context.l10n))
              NavigationDestination(
                icon: Icon(t.icon),
                selectedIcon: Icon(t.selected),
                label: t.label,
              ),
          ],
        ),
      ),
    );
  }
}
