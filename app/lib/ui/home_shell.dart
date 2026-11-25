import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/share_receiver.dart';
import '../state/app_controller.dart';
import '../state/calendar_sync_controller.dart';

import 'calendar_tab.dart';
import 'home_tab.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memories_tab.dart';
import 'places_tab.dart';
import 'save_place_sheet.dart';

/// 下部タブ (ホーム・カレンダー・行きたい・思い出)。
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
  ];

  final _calendar = GlobalKey<CalendarTabState>();
  var _index = 0;
  StreamSubscription<String>? _shared;

  /// アプリに戻ってきたとき、端末カレンダーを読み直す (予定が増えているかもしれない)。
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    // 端末カレンダーの読み取りがオンなら、開いたときに「予定あり」の日を作り直す
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(calendarSyncProvider.notifier).sync();
    });
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(calendarSyncProvider.notifier).sync(),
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
    super.dispose();
  }

  /// ほかの画面からタブを切り替える (ホームの「行きたい場所を見る」など)。
  void select(int index) => setState(() => _index = index);

  /// カレンダーのタブにして、その日を選ぶ (ホームの次のおでかけから)。
  void showOnCalendar(DateTime day) {
    select(1);
    _calendar.currentState?.show(day);
  }

  Widget? _fab(BuildContext context) => switch (_index) {
    1 => FloatingActionButton(
      key: const Key('calendar.add'),
      tooltip: context.l10n.addPlanTooltip,
      onPressed: () => _calendar.currentState?.addPlan(),
      child: const Icon(Icons.add),
    ),
    2 => FloatingActionButton.extended(
      key: const Key('places.add'),
      icon: const Icon(Icons.add),
      label: Text(context.l10n.savePlaceButton),
      onPressed: () => showSavePlaceSheet(context),
    ),
    3 => FloatingActionButton(
      key: const Key('memories.add'),
      tooltip: context.l10n.addMemoryTooltip,
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const MakeMemoryScreen())),
      child: const Icon(Icons.add),
    ),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final unpaired =
        ref.watch(appControllerProvider).value?.pair?.isUnpaired ?? false;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          const HomeTab(),
          CalendarTab(key: _calendar),
          const PlacesTab(),
          const MemoriesTab(),
        ],
      ),
      floatingActionButton: unpaired ? null : _fab(context),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: select,
        destinations: [
          for (final t in _tabs(context.l10n))
            NavigationDestination(
              icon: Icon(t.icon),
              selectedIcon: Icon(t.selected),
              label: t.label,
            ),
        ],
      ),
    );
  }
}
