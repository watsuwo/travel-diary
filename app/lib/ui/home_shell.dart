import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';

import 'calendar_tab.dart';
import 'home_tab.dart';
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
  static const _tabs = [
    (label: 'ホーム', icon: Icons.home_outlined, selected: Icons.home),
    (
      label: 'カレンダー',
      icon: Icons.calendar_month_outlined,
      selected: Icons.calendar_month,
    ),
    (label: '行きたい', icon: Icons.favorite_border, selected: Icons.favorite),
    (
      label: '思い出',
      icon: Icons.photo_library_outlined,
      selected: Icons.photo_library,
    ),
  ];

  final _calendar = GlobalKey<CalendarTabState>();
  var _index = 0;

  /// ほかの画面からタブを切り替える (ホームの「行きたい場所を見る」など)。
  void select(int index) => setState(() => _index = index);

  Widget? _fab(BuildContext context) => switch (_index) {
    1 => FloatingActionButton(
      key: const Key('calendar.add'),
      tooltip: '予定を追加',
      onPressed: () => _calendar.currentState?.addPlan(),
      child: const Icon(Icons.add),
    ),
    2 => FloatingActionButton.extended(
      key: const Key('places.add'),
      icon: const Icon(Icons.add),
      label: const Text('保存'),
      onPressed: () => showSavePlaceSheet(context),
    ),
    3 => FloatingActionButton(
      key: const Key('memories.add'),
      tooltip: '思い出を追加',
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
          for (final t in _tabs)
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
